// Package multilink implements per-connection multi-interface load balancing,
// health monitoring, and traffic accounting for Evolith's Go core.
//
// Design inspired by net-merge (MIT): independent outbound connections are
// distributed across healthy physical links (Wi-Fi, Cellular, Ethernet, USB)
// rather than bonding a single stream across multiple paths.
package multilink

import (
	"encoding/json"
	"net"
	"net/netip"
	"runtime"
	"strings"
	"sync"
	"sync/atomic"
	"syscall"
	"time"
)

const (
	ModeSmart    = "smart"
	ModeBalanced = "balanced"
	ModePriority = "priority"
)

// SocketBinder binds a socket file descriptor to a specific OS network (used
// on Android via ConnectivityManager Network.bindSocket).
type SocketBinder interface {
	BindSocket(fd int32, netID string) bool
}

// LinkInfo describes one physical network interface and its live stats.
type LinkInfo struct {
	ID           string  `json:"id"`
	Name         string  `json:"name"`
	Type         string  `json:"type"` // wifi, cellular, ethernet, usb, other
	LocalIP      string  `json:"local_ip,omitempty"`
	SubID        int     `json:"sub_id,omitempty"`
	SlotIndex    int     `json:"slot_index,omitempty"`
	Validated    bool    `json:"validated"`
	DownKbps     int64   `json:"down_kbps,omitempty"`
	UpKbps       int64   `json:"up_kbps,omitempty"`
	Connected    bool    `json:"connected"`
	HasInternet  bool    `json:"has_internet"`
	Enabled      bool    `json:"enabled"`
	Healthy      bool    `json:"healthy"`
	ActiveConns  int64   `json:"active_conns"`
	TotalConns   int64   `json:"total_conns"`
	BytesRx      int64   `json:"bytes_rx"`
	BytesTx      int64   `json:"bytes_tx"`
	SpeedRxBps   int64   `json:"speed_rx_bps"`
	SpeedTxBps   int64   `json:"speed_tx_bps"`
	SharePercent float64 `json:"share_percent"`
	LatencyMs    int64   `json:"latency_ms"`
}

// State is the full snapshot returned by GET /api/multilink.
type State struct {
	Enabled           bool       `json:"enabled"`
	Mode              string     `json:"mode"`
	MobileDataEnabled bool       `json:"mobile_data_enabled"`
	MobileLimitMB     int64      `json:"mobile_limit_mb"`
	MobileUsedBytes   int64      `json:"mobile_used_bytes"`
	ExcludedIDs       []string   `json:"excluded_ids"`
	PriorityOrder     []string   `json:"priority_order"`
	AutoFailover      bool       `json:"auto_failover"`
	AutoRecovery      bool       `json:"auto_recovery"`
	Status            string     `json:"status"` // inactive, active, running, error
	Error             string     `json:"error,omitempty"`
	Links             []LinkInfo `json:"links"`
}

// Config updates Multi-Link settings from POST /api/multilink.
type Config struct {
	Enabled           *bool     `json:"enabled,omitempty"`
	Mode              *string   `json:"mode,omitempty"`
	MobileDataEnabled *bool     `json:"mobile_data_enabled,omitempty"`
	MobileLimitMB     *int64    `json:"mobile_limit_mb,omitempty"`
	ExcludedIDs       *[]string `json:"excluded_ids,omitempty"`
	PriorityOrder     *[]string `json:"priority_order,omitempty"`
	AutoFailover      *bool     `json:"auto_failover,omitempty"`
	AutoRecovery      *bool     `json:"auto_recovery,omitempty"`
}

type linkStats struct {
	info        LinkInfo
	activeConns atomic.Int64
	totalConns  atomic.Int64
	bytesRx     atomic.Int64
	bytesTx     atomic.Int64
	prevRx      int64
	prevTx      int64
	speedRx     int64
	speedTx     int64
	failures    int
	cooldownEnd time.Time
}

var (
	mu                sync.RWMutex
	enabled           bool
	mode              = ModeSmart
	mobileDataEnabled = true
	mobileLimitMB     int64
	excluded          = map[string]bool{}
	priorityOrder     []string
	autoFailover      = true
	autoRecovery      = true
	links             = map[string]*linkStats{}
	linkOrder         []string
	rrCounter         atomic.Uint64
	binder            SocketBinder
	lastSampleAt      = time.Now()
)

// SetBinder registers the platform socket binder (Android).
func SetBinder(b SocketBinder) {
	mu.Lock()
	binder = b
	mu.Unlock()
}

// Enabled reports whether Multi-Link is active.
func Enabled() bool {
	mu.RLock()
	defer mu.RUnlock()
	return enabled
}

// EligibleCount returns the number of connected, internet-capable, enabled links.
func EligibleCount() int {
	mu.RLock()
	defer mu.RUnlock()
	count := 0
	for _, id := range linkOrder {
		st := links[id]
		if st == nil || !st.info.Connected || !st.info.HasInternet || excluded[id] {
			continue
		}
		if st.info.Type == "cellular" && !mobileDataEnabled {
			continue
		}
		count++
	}
	return count
}

// SetConfig applies Multi-Link configuration updates.
func SetConfig(cfg Config) State {
	mu.Lock()
	if cfg.Mode != nil {
		switch *cfg.Mode {
		case ModeSmart, ModeBalanced, ModePriority:
			mode = *cfg.Mode
		}
	}
	if cfg.MobileDataEnabled != nil {
		mobileDataEnabled = *cfg.MobileDataEnabled
	}
	if cfg.MobileLimitMB != nil && *cfg.MobileLimitMB >= 0 {
		mobileLimitMB = *cfg.MobileLimitMB
	}
	if cfg.ExcludedIDs != nil {
		excluded = map[string]bool{}
		for _, id := range *cfg.ExcludedIDs {
			if id != "" {
				excluded[id] = true
			}
		}
	}
	if cfg.PriorityOrder != nil {
		priorityOrder = append([]string(nil), (*cfg.PriorityOrder)...)
	}
	if cfg.AutoFailover != nil {
		autoFailover = *cfg.AutoFailover
	}
	if cfg.AutoRecovery != nil {
		autoRecovery = *cfg.AutoRecovery
	}
	if cfg.Enabled != nil {
		enabled = *cfg.Enabled
	}
	mu.Unlock()
	if runtime.GOOS != "android" {
		RefreshDesktopLinks()
	}
	return GetState()
}

// UpdatePhysicalNetworks replaces the known physical interfaces (called from
// Android ConnectivityManager callbacks).
func UpdatePhysicalNetworks(rawJSON string) {
	var incoming []LinkInfo
	if err := json.Unmarshal([]byte(rawJSON), &incoming); err != nil {
		return
	}
	mu.Lock()
	defer mu.Unlock()
	seen := map[string]bool{}
	nextOrder := make([]string, 0, len(incoming))
	for _, item := range incoming {
		if item.ID == "" {
			continue
		}
		seen[item.ID] = true
		nextOrder = append(nextOrder, item.ID)
		if st, ok := links[item.ID]; ok {
			st.info.Name = item.Name
			st.info.Type = item.Type
			st.info.LocalIP = item.LocalIP
			st.info.SubID = item.SubID
			st.info.SlotIndex = item.SlotIndex
			st.info.Validated = item.Validated
			st.info.DownKbps = item.DownKbps
			st.info.UpKbps = item.UpKbps
			st.info.Connected = item.Connected
			st.info.HasInternet = item.HasInternet
			if item.LatencyMs > 0 {
				st.info.LatencyMs = item.LatencyMs
			}
			st.info.Enabled = !excluded[item.ID] && (item.Type != "cellular" || mobileDataEnabled)
		} else {
			item.Healthy = true
			item.Enabled = !excluded[item.ID] && (item.Type != "cellular" || mobileDataEnabled)
			links[item.ID] = &linkStats{info: item}
		}
	}
	for id := range links {
		if !seen[id] {
			delete(links, id)
		}
	}
	linkOrder = nextOrder
}

// RefreshDesktopLinks discovers active physical IPv4 interfaces on desktop OSes.
func RefreshDesktopLinks() {
	ifaces, err := net.Interfaces()
	if err != nil {
		return
	}
	var discovered []LinkInfo
	for _, iface := range ifaces {
		if iface.Flags&net.FlagUp == 0 || iface.Flags&net.FlagLoopback != 0 {
			continue
		}
		lower := strings.ToLower(iface.Name)
		if strings.Contains(lower, "wintun") ||
			strings.Contains(lower, "evolith") ||
			strings.Contains(lower, "arman") ||
			strings.Contains(lower, "vpn") ||
			strings.Contains(lower, "wireguard") ||
			strings.Contains(lower, "utun") ||
			strings.Contains(lower, "tun") ||
			strings.Contains(lower, "tap") ||
			strings.Contains(lower, "vethernet") ||
			strings.Contains(lower, "wsl") ||
			strings.Contains(lower, "vmware") ||
			strings.Contains(lower, "vbox") ||
			strings.Contains(lower, "loopback") ||
			strings.Contains(lower, "virtual") {
			continue
		}
		addrs, err := iface.Addrs()
		if err != nil {
			continue
		}
		var ip4 string
		for _, a := range addrs {
			if p, err := netip.ParsePrefix(a.String()); err == nil {
				addr := p.Addr().Unmap()
				if addr.Is4() && !addr.IsLoopback() && !addr.IsLinkLocalUnicast() {
					ip4 = addr.String()
					break
				}
			}
		}
		if ip4 == "" {
			continue
		}
		typ := "other"
		switch {
		case strings.Contains(lower, "wi-fi") || strings.Contains(lower, "wifi") || strings.Contains(lower, "wlan"):
			typ = "wifi"
		case strings.Contains(lower, "usb") || strings.Contains(lower, "rndis"):
			typ = "usb"
		case strings.Contains(lower, "eth") || strings.Contains(lower, "en"):
			typ = "ethernet"
		}
		discovered = append(discovered, LinkInfo{
			ID:          iface.Name,
			Name:        iface.Name,
			Type:        typ,
			LocalIP:     ip4,
			Connected:   true,
			HasInternet: true,
		})
	}
	b, _ := json.Marshal(discovered)
	UpdatePhysicalNetworks(string(b))
}

// GetState computes live speeds, shares, and returns the current Multi-Link state.
func GetState() State {
	if runtime.GOOS != "android" {
		RefreshDesktopLinks()
	}
	mu.Lock()
	defer mu.Unlock()
	now := time.Now()
	dt := now.Sub(lastSampleAt).Seconds()
	if dt < 0.25 {
		dt = 0
	} else {
		lastSampleAt = now
	}

	var totalTraffic int64
	var mobileUsed int64
	for _, id := range linkOrder {
		st := links[id]
		if st == nil {
			continue
		}
		rx := st.bytesRx.Load()
		tx := st.bytesTx.Load()
		totalTraffic += rx + tx
		if st.info.Type == "cellular" {
			mobileUsed += rx + tx
		}
		if dt > 0 {
			st.speedRx = int64(float64(rx-st.prevRx) / dt)
			st.speedTx = int64(float64(tx-st.prevTx) / dt)
			if st.speedRx < 0 {
				st.speedRx = 0
			}
			if st.speedTx < 0 {
				st.speedTx = 0
			}
			st.prevRx = rx
			st.prevTx = tx
		}
	}

	outLinks := make([]LinkInfo, 0, len(linkOrder))
	eligibleCount := 0
	for _, id := range linkOrder {
		st := links[id]
		if st == nil {
			continue
		}
		info := st.info
		info.Enabled = !excluded[id] && (info.Type != "cellular" || mobileDataEnabled)
		info.Healthy = st.cooldownEnd.IsZero() || now.After(st.cooldownEnd)
		info.ActiveConns = st.activeConns.Load()
		info.TotalConns = st.totalConns.Load()
		info.BytesRx = st.bytesRx.Load()
		info.BytesTx = st.bytesTx.Load()
		info.SpeedRxBps = st.speedRx
		info.SpeedTxBps = st.speedTx
		if totalTraffic > 0 {
			info.SharePercent = float64(info.BytesRx+info.BytesTx) * 100.0 / float64(totalTraffic)
		}
		if info.Connected && info.HasInternet && info.Enabled {
			eligibleCount++
		}
		outLinks = append(outLinks, info)
	}

	excl := make([]string, 0, len(excluded))
	for id := range excluded {
		excl = append(excl, id)
	}

	status := "inactive"
	errMsg := ""
	if enabled {
		if eligibleCount >= 2 {
			status = "running"
		} else if eligibleCount == 1 {
			status = "active"
		} else {
			status = "error"
			errMsg = "NO_ELIGIBLE_LINKS"
		}
	}

	return State{
		Enabled:           enabled,
		Mode:              mode,
		MobileDataEnabled: mobileDataEnabled,
		MobileLimitMB:     mobileLimitMB,
		MobileUsedBytes:   mobileUsed,
		ExcludedIDs:       excl,
		PriorityOrder:     append([]string(nil), priorityOrder...),
		AutoFailover:      autoFailover,
		AutoRecovery:      autoRecovery,
		Status:            status,
		Error:             errMsg,
		Links:             outLinks,
	}
}

// PickLink selects the next network link according to the active scheduler mode.
func PickLink() (id string, localIP string, ok bool) {
	mu.RLock()
	defer mu.RUnlock()
	if !enabled {
		return "", "", false
	}
	now := time.Now()
	var mobileUsed int64
	if mobileLimitMB > 0 {
		for _, st := range links {
			if st.info.Type == "cellular" {
				mobileUsed += st.bytesRx.Load() + st.bytesTx.Load()
			}
		}
	}
	limitBytes := mobileLimitMB * 1024 * 1024

	candidates := make([]*linkStats, 0, len(linkOrder))
	for _, lid := range linkOrder {
		st := links[lid]
		if st == nil || !st.info.Connected || !st.info.HasInternet || excluded[lid] {
			continue
		}
		if st.info.Type == "cellular" {
			if !mobileDataEnabled {
				continue
			}
			if limitBytes > 0 && mobileUsed >= limitBytes {
				continue
			}
		}
		if autoRecovery && !st.cooldownEnd.IsZero() && now.Before(st.cooldownEnd) {
			continue
		}
		if !autoRecovery && st.failures >= 3 {
			continue
		}
		candidates = append(candidates, st)
	}
	if len(candidates) == 0 {
		// If autoFailover is enabled and cooldowns filtered everything out,
		// fall back to any connected non-excluded link rather than dropping all traffic.
		if autoFailover {
			for _, lid := range linkOrder {
				st := links[lid]
				if st == nil || !st.info.Connected || !st.info.HasInternet || excluded[lid] {
					continue
				}
				if st.info.Type == "cellular" && (!mobileDataEnabled || (limitBytes > 0 && mobileUsed >= limitBytes)) {
					continue
				}
				candidates = append(candidates, st)
			}
		}
		if len(candidates) == 0 {
			return "", "", false
		}
	}

	var chosen *linkStats
	switch mode {
	case ModePriority:
		chosen = bestByPriority(candidates, priorityOrder)
	case ModeBalanced:
		idx := rrCounter.Add(1) - 1
		chosen = candidates[idx%uint64(len(candidates))]
	default: // ModeSmart
		chosen = bestSmart(candidates)
	}
	return chosen.info.ID, chosen.info.LocalIP, true
}

func typeRank(t string) int {
	switch t {
	case "ethernet":
		return 0
	case "wifi":
		return 1
	case "usb":
		return 2
	case "cellular":
		return 3
	default:
		return 4
	}
}

func bestByPriority(c []*linkStats, order []string) *linkStats {
	for _, id := range order {
		for _, item := range c {
			if item.info.ID == id {
				return item
			}
		}
	}
	best := c[0]
	for _, item := range c[1:] {
		if typeRank(item.info.Type) < typeRank(best.info.Type) {
			best = item
		}
	}
	return best
}

func bestSmart(c []*linkStats) *linkStats {
	// Score = activeConns*50 + latencyMs + typePenalty; break ties with round-robin.
	start := int(rrCounter.Add(1) % uint64(len(c)))
	best := c[start]
	bestScore := smartScore(best)
	for i := 1; i < len(c); i++ {
		cand := c[(start+i)%len(c)]
		s := smartScore(cand)
		if s < bestScore {
			best = cand
			bestScore = s
		}
	}
	return best
}

func smartScore(st *linkStats) int64 {
	lat := st.info.LatencyMs
	if lat <= 0 {
		lat = 40
	}
	unvalidatedPenalty := int64(0)
	if !st.info.Validated {
		unvalidatedPenalty = 35
	}
	return st.activeConns.Load()*45 + lat + int64(st.failures*120) + unvalidatedPenalty + int64(typeRank(st.info.Type)*8)
}

// BindRawConn binds an Android socket file descriptor to linkID if a binder is set.
func BindRawConn(c syscall.RawConn, linkID string) error {
	mu.RLock()
	b := binder
	mu.RUnlock()
	if b == nil || linkID == "" {
		return nil
	}
	return c.Control(func(fd uintptr) {
		b.BindSocket(int32(fd), linkID)
	})
}

// RecordSuccess clears any failure cooldown for linkID and updates RTT.
func RecordSuccess(linkID string, rtt time.Duration) {
	mu.Lock()
	if st, ok := links[linkID]; ok {
		st.failures = 0
		st.cooldownEnd = time.Time{}
		if rtt > 0 {
			st.info.LatencyMs = rtt.Milliseconds()
		}
	}
	mu.Unlock()
}

// RecordFailure tracks dial failures and puts an unhealthy link on temporary cooldown.
func RecordFailure(linkID string) {
	mu.Lock()
	if st, ok := links[linkID]; ok {
		st.failures++
		if st.failures >= 2 {
			st.cooldownEnd = time.Now().Add(15 * time.Second)
		}
	}
	mu.Unlock()
}

// WrapConn wraps conn to account real rx/tx bytes and active connections for linkID.
func WrapConn(conn net.Conn, linkID string) net.Conn {
	if conn == nil || linkID == "" {
		return conn
	}
	mu.RLock()
	st := links[linkID]
	mu.RUnlock()
	if st == nil {
		return conn
	}
	st.activeConns.Add(1)
	st.totalConns.Add(1)
	return &trackedConn{Conn: conn, st: st}
}

type trackedConn struct {
	net.Conn
	st     *linkStats
	closed atomic.Bool
}

func (t *trackedConn) Read(p []byte) (int, error) {
	n, err := t.Conn.Read(p)
	if n > 0 {
		t.st.bytesRx.Add(int64(n))
	}
	return n, err
}

func (t *trackedConn) Write(p []byte) (int, error) {
	n, err := t.Conn.Write(p)
	if n > 0 {
		t.st.bytesTx.Add(int64(n))
	}
	return n, err
}

func (t *trackedConn) Close() error {
	if t.closed.CompareAndSwap(false, true) {
		t.st.activeConns.Add(-1)
	}
	return t.Conn.Close()
}
