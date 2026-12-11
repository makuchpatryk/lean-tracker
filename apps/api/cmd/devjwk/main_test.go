package main

import (
	"crypto/ecdsa"
	"crypto/elliptic"
	"encoding/base64"
	"encoding/json"
	"os"
	"path/filepath"
	"testing"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

func TestServiceRoleTokenIsVerifiableWithTheKeyFile(t *testing.T) {
	dir := t.TempDir()
	keysPath := filepath.Join(dir, "jwt-keys.json")
	if err := run(keysPath); err != nil {
		t.Fatalf("run() = %v", err)
	}
	tokenPath := filepath.Join(dir, "service-role.jwt")
	if err := runServiceRole(keysPath, tokenPath); err != nil {
		t.Fatalf("runServiceRole() = %v", err)
	}
	keysJSON := readFile(t, keysPath)
	var keys []jwk
	if err := json.Unmarshal(keysJSON, &keys); err != nil {
		t.Fatal(err)
	}

	claims := jwt.MapClaims{}
	parsed, err := jwt.ParseWithClaims(string(readFile(t, tokenPath)), claims, func(tok *jwt.Token) (any, error) {
		if tok.Header["kid"] != keys[0].Kid {
			t.Errorf("kid = %v, want %s", tok.Header["kid"], keys[0].Kid)
		}
		return publicKey(t, keys[0]), nil
	}, jwt.WithValidMethods([]string{"ES256"}), jwt.WithTimeFunc(time.Now))
	if err != nil || !parsed.Valid {
		t.Fatalf("token does not verify with the key file: %v", err)
	}
	if claims["role"] != "service_role" {
		t.Errorf("role = %v, want service_role", claims["role"])
	}
}

func TestServiceRoleNeedsAKeyFile(t *testing.T) {
	if _, err := signServiceRole([]byte("[]"), time.Now()); err == nil {
		t.Error("an empty key array: err = nil, want an error")
	}
	if _, err := signServiceRole([]byte("not json"), time.Now()); err == nil {
		t.Error("garbage: err = nil, want an error")
	}
}

func publicKey(t *testing.T, k jwk) *ecdsa.PublicKey {
	t.Helper()
	d, err := base64.RawURLEncoding.DecodeString(k.D)
	if err != nil {
		t.Fatal(err)
	}
	priv, err := ecdsa.ParseRawPrivateKey(elliptic.P256(), d)
	if err != nil {
		t.Fatal(err)
	}
	return &priv.PublicKey
}

func readFile(t *testing.T, path string) []byte {
	t.Helper()
	data, err := os.ReadFile(path) //nolint:gosec // G304: a path under t.TempDir()
	if err != nil {
		t.Fatal(err)
	}
	return data
}
