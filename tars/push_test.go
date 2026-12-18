package tars

import (
	"testing"

	"github.com/TarsCloud/TarsGo/tars/protocol/res/requestf"
)

func TestPushSubscriptionDoesNotCompletePendingCalls(t *testing.T) {
	var proxy ServantProxy
	var adapter AdapterProxy
	var received string
	proxy.SetPushCallback(func(data []byte) { received += string(data) })
	adapter.pushCallback.Store(&proxy.pushCallback)
	adapter.resp.Store(int32(42), make(chan *requestf.ResponsePacket))
	packet := &requestf.ResponsePacket{IVersion: 1, SBuffer: []int8{97}}
	adapter.onPush(packet)
	packet.IRet = -99
	adapter.onPush(packet)
	if !adapter.HasPendingRequests() || received != "a" {
		t.Fatalf("push interfered with RPC: %q", received)
	}
	adapter.resp.Delete(int32(42))
	proxy.SetPushCallback(nil)
	packet.IRet = 0
	adapter.onPush(packet)
	if adapter.HasPendingRequests() || received != "a" {
		t.Fatalf("unsubscribe failed: %q", received)
	}
	proxy.SetPushCallback(func([]byte) { received += "b" })
	adapter.onPush(packet)
	if received != "ab" {
		t.Fatalf("replacement not visible: %q", received)
	}
}
