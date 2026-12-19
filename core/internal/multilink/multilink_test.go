package multilink

import (
	"testing"
)

func boolPtr(v bool) *bool    { return &v }
func strPtr(v string) *string { return &v }
func int64Ptr(v int64) *int64 { return &v }

const testLinksJSON = `[
	{"id":"wifi0","name":"Wi-Fi","type":"wifi","connected":true,"has_internet":true,"latency_ms":15},
	{"id":"cell0","name":"Mobile Data","type":"cellular","connected":true,"has_internet":true,"latency_ms":45}
]`

func TestMultiLinkBalancedAndPrioritySelection(t *testing.T) {
	SetConfig(Config{
		Enabled:           boolPtr(true),
		Mode:              strPtr(ModeBalanced),
		MobileDataEnabled: boolPtr(true),
		MobileLimitMB:     int64Ptr(0),
	})
	UpdatePhysicalNetworks(testLinksJSON)

	a, _, okA := PickLink()
	b, _, okB := PickLink()
	if !okA || !okB {
		t.Fatalf("expected two picked links, got okA=%v okB=%v", okA, okB)
	}
	if a == b {
		t.Fatalf("expected balanced mode to alternate between links, got %s twice", a)
	}

	SetConfig(Config{Mode: strPtr(ModePriority)})
	UpdatePhysicalNetworks(testLinksJSON)
	p, _, okP := PickLink()
	if !okP || p != "wifi0" {
		t.Fatalf("expected priority mode to pick wifi0 first, got %q ok=%v", p, okP)
	}
}

func TestMultiLinkMobileLimitAndCooldown(t *testing.T) {
	SetConfig(Config{
		Enabled:           boolPtr(true),
		Mode:              strPtr(ModeBalanced),
		MobileDataEnabled: boolPtr(true),
		MobileLimitMB:     int64Ptr(1),
	})
	UpdatePhysicalNetworks(testLinksJSON)

	// Simulate 2MB consumed on cellular link -> should exclude cell0.
	mu.Lock()
	if st, ok := links["cell0"]; ok {
		st.bytesRx.Store(2 * 1024 * 1024)
	}
	mu.Unlock()

	for i := 0; i < 4; i++ {
		id, _, ok := PickLink()
		if !ok || id != "wifi0" {
			t.Fatalf("expected mobile data limit to restrict picks to wifi0, got %q ok=%v", id, ok)
		}
	}

	// Clean up state.
	SetConfig(Config{Enabled: boolPtr(false), MobileLimitMB: int64Ptr(0)})
}
