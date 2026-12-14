# PWM Generator — Datasheet

`pwm` generates a pulse-width-modulated output with a programmable period and duty cycle. New
period and duty values never cut a pulse short: they take effect at the start of the next PWM
period, so the output never glitches. A one-cycle `period_end` pulse marks the end of every
period, for software or other blocks that need to stay in step with the output.

## Features

- Period and duty cycle set by WIDTH-bit inputs (WIDTH is a parameter, default 8)
- Glitch-free updates: `period` and `duty` are sampled once, at the start of each PWM period
- Duty cycle from 0% (`duty = 0`) to 100% (`duty > period`)
- `period_end` pulse on the last cycle of every period
- Enable input that stops the output low

## Configuration Parameters

| Name | Default | Description |
|------|---------|-------------|
| WIDTH | 8 | Width of the counter and of the `period` and `duty` inputs (2 to 32) |

## Signal Description

| Signal | Direction | Width | Description |
|--------|-----------|-------|-------------|
| `clk` | input | 1 | Clock. Everything changes on the rising edge. |
| `rst_n` | input | 1 | Reset, active low, **synchronous**. |
| `en` | input | 1 | Enable. While low, the generator is stopped. |
| `period` | input | WIDTH | PWM period minus one: one PWM period lasts `period + 1` clock cycles. |
| `duty` | input | WIDTH | Number of cycles per period the output is high. |
| `pwm_o` | output | 1 | PWM output. Registered. |
| `period_end` | output | 1 | High for one cycle, on the last cycle of each period. Registered. |

## Functional Description

The generator has a WIDTH-bit counter and two shadow registers, `period_q` and `duty_q`, that hold
the values in use for the current period.

**Starting.** On a rising edge where `en == 1` and the generator is stopped, the generator starts a
period: it loads `period_q <= period` and `duty_q <= duty`, and sets the counter to 0.

**Counting.** While running, the counter goes up by one on every rising edge. On the edge where the
counter equals `period_q`, the period ends: the counter returns to 0 and the shadow registers load
the current `period` and `duty` inputs. A period therefore lasts exactly `period_q + 1` cycles, and
a change to `period` or `duty` in the middle of a period has no effect until the next one.

**Output.** During a period, `pwm_o` is high in the cycles where the counter is less than `duty_q`,
and low otherwise. So the output is high for `min(duty_q, period_q + 1)` cycles at the start of each
period:

- `duty_q == 0`: `pwm_o` stays low (0%).
- `duty_q > period_q`: `pwm_o` stays high for the whole period (100%).

**Period end.** `period_end` is high in the last cycle of each period, the cycle where the counter
equals `period_q`.

**Stopping.** On a rising edge where `en == 0`, the generator stops: the counter returns to 0,
and `pwm_o` and `period_end` are low from that edge on. A period in progress is abandoned. The
next edge with `en == 1` starts a new period as described above.

**Output timing.** pwm_o and period_end come from flip-flops. They are updated on the same
rising edge as the counter, from the counter's *new* value, so in every cycle they match the
counter value of that same cycle, with no extra cycle of delay. In the first cycle of a period
(counter 0), pwm_o is already high when duty_q > 0.

Example: period = 3 and duty = 2, so a period lasts 4 cycles and the output is high for 2 of
them:

| Cycle of the period | 0 | 1 | 2 | 3 | 0 (next period) |
|---|---|---|---|---|---|
| Counter | 0 | 1 | 2 | 3 | 0 |
| pwm_o | 1 | 1 | 0 | 0 | 1 |
| period_end | 0 | 0 | 0 | 1 | 0 |

## Reset Behavior

When `rst_n == 0` at a rising edge, the generator stops, the counter and both shadow registers are
cleared, and both outputs go low.

| Signal | Reset value |
|--------|-------------|
| `pwm_o` | 0 |
| `period_end` | 0 |
