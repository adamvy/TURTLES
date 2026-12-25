# T0 graphics and ChatGPT

Run `./demo` from the repository root. This builds `build/turtles-demo.elf` with the existing assembler. The ordinary `npm run build` image and the browser REPL remain independent.

| Option | Purpose |
| --- | --- |
| `--offline` | Skip npm and ChatGPT. The same compiler and graphics are available. |
| `--monitor` | Start offline with the interpreter and graphics. Load the native compiler later using `'compiler.t0 include`. |
| `--afterglow` | Boot the offline animation, then return to T0. See [compiler and playback](../../src/arm/COMPILER.md). |
| `--headless` | Run without a GUI. Use `point print` to inspect pixels. |
| `--models` | List models for the selected account and exit. |
| `--model SLUG` | Select a model. The first visible model is the default. |
| `--account work` | Sign in or resume a separate account by local name. The default name is `default`. |
| `--login` | Reauthorize the selected account. |
| `--logout` | Revoke the selected session and clear local tokens. |

## Connection

Use a desktop browser on the same computer as the terminal. The launcher starts a temporary callback listener on 127.0.0.1, requests ChatGPT plan usage via OAuth with PKCE, verifies the ID token, and closes the listener. Your plan and workspace must allow this integration. No API key or Codex installation is needed. [Manage ChatGPT usage](https://chatgpt.com/settings/usage).

Credentials are stored in a private file under `$XDG_CONFIG_HOME/turtles/chatgpt.json` (default `~/.config/turtles/chatgpt.json`). Sign-out keeps the host ID and account registration for the next login. Avoid sharing the file or the sign-in URL. Only the launcher talks to OpenAI. Each request is independent, with no framebuffer or session history attached. Model input includes the contents of the string passed to `ask`, including any data a program puts there.

## Machine

QEMU boots the ELF directly on a Cortex-A53, `virt-9.2`, 512 MiB, no NIC or disk. Set `QEMU` to an absolute path to override `qemu-system-aarch64`. If the executable has no GTK, SDL or Cocoa display, install the GUI package for your OS. If QEMU cannot find `vgabios-ramfb.bin`, install the QEMU ROMs or SeaBIOS package.

* UART0 uses the terminal. The QEMU window displays guest RAM at 0x47000000 via ramfb. Each row holds 180 XRGB8888 pixels. `fb 16711680 poke` writes red to the top-left pixel. Stores outside the framebuffer or at unaligned addresses are ignored.
* UART1 connects to the launcher over an inherited socket. `ask` sends a UTF-8 prompt of 1–3000 bytes followed by NUL and returns immediately. The host handles requests in order and streams complete lines back as they arrive. It discards any unfinished tail on an interrupted request.
* When no keyboard byte is ready, the same CPU polls UART1. Incoming lines run as T0, even without a prior `ask`. Each UART has its own input buffer. Both use the same stack, definitions, framebuffer and native compiler. Both can read guest memory and install privileged AArch64 code. There's no preemption, so a long computation delays both inputs. Keep each generated definition on one line. Restart the launcher to reset.

## Verification

From the root, run

```sh
npm ci --prefix tools/demo --ignore-scripts
node --test tools/demo/demo.test.mjs
```

These tests use a simulated provider and real headless QEMU. They check token validation, streamed execution, error recovery and framebuffer reads. No signed-in account is used.
