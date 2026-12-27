package tars

import (
	"testing"

	"github.com/TarsCloud/TarsGo/tars/protocol/codec"
	"github.com/TarsCloud/TarsGo/tars/protocol/res/basef"
	"github.com/TarsCloud/TarsGo/tars/protocol/res/requestf"
)

func TestTupResponseEnvelope(t *testing.T) {
	protocol := &Protocol{}
	for _, version := range []int16{2, basef.TUPVERSION} {
		rsp := requestf.ResponsePacket{IVersion: version, IRequestId: 77, Status: map[string]string{"trace": "id"}}
		if version == 2 {
			rsp.IRet = basef.TARSSERVERDECODEERR
			rsp.SResultDesc = "unsupported TUP v2"
		}
		wire := protocol.rsp2Byte(&rsp)
		var packet requestf.RequestPacket
		if err := packet.ReadFrom(codec.NewReader(wire[4:])); err != nil {
			t.Fatal(err)
		}
		if packet.IVersion != version || packet.IRequestId != 77 || packet.Status["trace"] != "id" ||
			len(packet.SBuffer) != 2 || packet.SBuffer[0] != 8 || packet.SBuffer[1] != 12 {
			t.Fatalf("invalid TUP envelope: %+v", packet)
		}
		if version == 2 && (packet.Status["STATUS_RESULT_CODE"] != "-1" || packet.Status["STATUS_RESULT_DESC"] != rsp.SResultDesc) {
			t.Fatalf("missing error: %v", packet.Status)
		}
		if len(rsp.Status) != 1 {
			t.Fatal("modified application status")
		}
		timeout := protocol.InvokeTimeout(wire)
		if err := packet.ReadFrom(codec.NewReader(timeout[4:])); err != nil {
			t.Fatal(err)
		}
		if packet.IVersion != version || packet.IRequestId != 77 || packet.Status["STATUS_RESULT_CODE"] != "1" {
			t.Fatalf("invalid timeout: %+v", packet)
		}
	}
}
