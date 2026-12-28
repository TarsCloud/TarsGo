package rtimer

import (
	"testing"
	"time"
)

// TestTimeWheel test timewheel.
func TestTimeWheel(t *testing.T) {
	const workers = 100
	const delay = 500 * time.Millisecond
	elapsed := make(chan time.Duration, workers)
	for i := 0; i < workers; i++ {
		go func() {
			start := time.Now()
			<-After(delay)
			elapsed <- time.Since(start)
		}()
	}
	deadline := time.After(10 * time.Second)
	for i := 0; i < workers; i++ {
		select {
		case d := <-elapsed:
			if d < delay-delay/time.Duration(accuracy) {
				t.Errorf("timer fired too early: %v", d)
			}
		case <-deadline:
			t.Fatalf("only %d of %d timers fired", i, workers)
		}
	}
}

// BenchmarkTimeWheel benchmarks timewheel.
func BenchmarkTimeWheel(b *testing.B) {
	for i := 0; i < b.N; i++ {
		After(time.Millisecond * 100)
	}
}

// BenchmarkTimeBase benchmark origin timer.
func BenchmarkTimeBase(b *testing.B) {
	for i := 0; i < b.N; i++ {
		time.After(time.Millisecond * 100)
	}
}
