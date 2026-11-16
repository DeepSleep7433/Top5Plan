package integration

import (
	"context"
	"errors"
	"testing"
	"time"

	"github.com/t5plan/t5/server/internal/auth"
)

func TestPairingCodeIsOneTimeAndTokenRevocable(t *testing.T) {
	st := testStore(t)
	ctx := context.Background()
	svc := &auth.Service{Store: st, TTL: 5 * time.Minute}
	code, _, err := svc.CreatePairingCode(ctx)
	if err != nil {
		t.Fatal(err)
	}
	dev, token, err := svc.Pair(ctx, code, "Windows 主力机", "windows")
	if err != nil {
		t.Fatal(err)
	}
	if token == "" || dev.ID == "" {
		t.Fatal("empty token or device id")
	}
	if _, _, err := svc.Pair(ctx, code, "重放设备", "android"); !errors.Is(err, auth.ErrInvalidCode) {
		t.Fatalf("pairing replay: %v", err)
	}
	got, err := svc.Authenticate(ctx, token)
	if err != nil {
		t.Fatal(err)
	}
	if got.ID != dev.ID {
		t.Fatalf("device mismatch: %s != %s", got.ID, dev.ID)
	}
	if err := svc.RevokeDevice(ctx, dev.ID); err != nil {
		t.Fatal(err)
	}
	if _, err := svc.Authenticate(ctx, token); !errors.Is(err, auth.ErrUnauthorized) {
		t.Fatalf("revoked token accepted: %v", err)
	}
}

func TestExpiredPairingCodeRejected(t *testing.T) {
	st := testStore(t)
	ctx := context.Background()
	svc := &auth.Service{Store: st, TTL: -time.Second}
	code, _, err := svc.CreatePairingCode(ctx)
	if err != nil {
		t.Fatal(err)
	}
	if _, _, err := svc.Pair(ctx, code, "设备", "android"); !errors.Is(err, auth.ErrInvalidCode) {
		t.Fatalf("expired code: %v", err)
	}
}
