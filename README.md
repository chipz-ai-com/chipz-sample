# Chipz sample project

Three short exercises to try [Chipz](https://chipz-ai.com), the AI harness for hardware
engineering, on designs that are free to use. You don't need any RTL of your own, so you can try
Chipz without putting your employer's code into a new tool.

| | Exercise | Mode | Time | Trial cost* |
|---|---|---|---|---|
| 1 | Understand and change an existing module | Vibe | 1 min | about $0.35 |
| 2 | Build a block from its datasheet | SDD | 10 min | about $2–3 |
| 3 | Plan, generate and run a verification environment | Verify | 8 min | about $3.30 |

\* Measured on the free trial's model, Claude Sonnet 4.6, in December 2026. Together they use
about a third of the $20 trial. With your own Anthropic key (Claude Sonnet 5.5) the same work costs
2–3 times less, and it doesn't count against the trial.

## Before you start

1. **Install the Chipz extension** for VS Code from the
   [Marketplace](https://marketplace.visualstudio.com/items?itemName=chipz-ai.chipz-ai).
2. **Sign up** with your invite code: run **Chipz: Sign Up (Invite Code)** from the Command
   Palette. No invite yet? [Request one](https://chipz-ai.com/#contact).
3. **Install the open-source EDA tools** (Icarus Verilog, Verilator, Yosys, and Python with
   cocotb, pyuvm and cocotb-coverage). The extension's
   [Prerequisites](https://marketplace.visualstudio.com/items?itemName=chipz-ai.chipz-ai) section
   has the commands for macOS and Linux.
4. **Check your setup**: run **Chipz: Check Environment**. Fix anything it marks missing.
5. **Clone this repo and open it** as your VS Code workspace:

   ```bash
   git clone https://github.com/chipz-ai-com/chipz-sample.git
   code chipz-sample
   ```

6. **Open the Chipz chat** (the Chipz icon in the activity bar). Keep the model on
   **Claude Sonnet 4.6 (free trial)**, or pick a model marked "your Anthropic key" if you added one.

## What's in here

```
rtl/debounce.sv      a small existing module (exercise 1)
specs/pwm.md         a PWM generator datasheet (exercise 2)
chipz/fifo_fwft/     a finished Chipz project: spec, micro-architecture, tasks and RTL of a
                     first-word-fall-through FIFO (exercise 3)
FEEDBACK.md          what we'd like to hear from you
```

The FIFO project is real Chipz output: Chipz wrote its micro-architecture, tasks and RTL from
`spec.md`. We then checked the RTL against the spec with our own randomized testbench.

## Exercise 1: understand and change an existing module (Vibe mode)

Pick **Vibe** in the mode selector, then send:

> Explain how rtl/debounce.sv works, and what happens to a glitch shorter than STABLE_CYCLES.

Then:

> Add an output 'pressed' to debounce that is high for exactly one clock cycle when btn_out goes
> from 0 to 1.

**What to look for:**

- Chipz reads the file from your workspace; you don't paste it.
- After the edit, Chipz lints and compiles the file itself and shows the result next to the file
  (lint ✓ · compile ✓).
- The change opens for review: accept it, or reject it to restore the file.

Try your own follow-ups, for example "make the reset value of btn_out a parameter", or "write
a small testbench that shows a glitch being ignored".

## Exercise 2: build a block from its datasheet (SDD mode)

Pick **SDD**, start a new chat, and name the project `pwm` when Chipz asks. Then send:

> Build this block from its spec: https://raw.githubusercontent.com/chipz-ai-com/chipz-sample/main/specs/pwm.md

Chipz works in stages and stops after each one, so you review before it goes on:

1. **Spec.** Chipz reads the datasheet and writes `chipz/pwm/spec.md`. Open it: it opens in the
   SDD viewer. Check the ports, the parameter and the rules for when new `period` and `duty`
   values take effect. Anything the datasheet doesn't say is listed under Open Questions, not
   guessed.
2. **Micro-architecture.** Reply "create the micro-architecture". Chipz writes `mas.md`, with
   block diagrams.
3. **Tasks.** Reply "create the tasks". Chipz splits the implementation into tasks in
   `tasks.md`.
4. **RTL.** Click **Run all** in the SDD viewer. Chipz writes the RTL task by task into
   `chipz/pwm/rtl/`, and lints and compiles each file as it goes.

**What to look for:** does `spec.md` match the datasheet? Is anything missing, or invented? Would
you have structured the micro-architecture the same way?

## Exercise 3: verify the FIFO (Verify mode)

Pick **Verify** and start a new chat. On the welcome card, choose the project `chipz/fifo_fwft`.
Then send:

> Generate a verification plan.

1. **Requirements.** Click **Confirm**. Chipz extracts the verifiable requirements from the spec,
   the micro-architecture and the RTL into `verification/requirements.md`.
2. **Plan.** Click **Generate Plan**. Chipz writes the verification plan: about 30 tests, with
   coverage items (`verification/vplan.yaml`, and a readable `vplan.md`).
3. **Testbenches.** Chipz now offers to generate testbenches for every test. Generating all of them
   uses a large part of the trial, so start with three. Send:

   > Generate testbenches for TEST-004, TEST-016 and TEST-024.

   Use the test IDs from your own plan if they differ: pick one that fills and drains the FIFO, one
   that reads and writes on the same edge, and one with random traffic. Chipz writes a cocotb +
   pyuvm testbench for each, and runs it.
4. **Simulation.** Open `verification/vplan.yaml` to get the Verification Console. Click **▶ Sim**
   on each test: you get pass or fail, and code coverage per type (line, branch, expression,
   toggle).

**What to look for:** are the tests the ones you would have written? Do the testbenches check
real behavior, or only exercise it? Try breaking the RTL (for example, let a write through when
the FIFO is full) and simulate again: the tests should fail.

## Then, your own design

When you're comfortable, try Chipz on RTL of your own, if you're allowed to. Chipz runs every tool
on your machine and never uploads your whole repo. But the files the agent reads pass through the
Chipz service to the model provider, and the service's logs keep short excerpts. Read
[what leaves your machine](https://chipz-ai.com/privacy.html) first.

## Feedback

This is early access, and your feedback decides what we build next. See [FEEDBACK.md](FEEDBACK.md).

## License

The content of this repository (the designs, the datasheet and the Chipz project) is free to use,
copy and change, with no conditions: see [LICENSE](LICENSE) (CC0 1.0). The Chipz extension itself
is proprietary software under its own license.
