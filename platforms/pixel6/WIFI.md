# Native Pixel 6 walking trial

On giraffe, connect the dedicated Pixel running the approved August stock build on slot B with debugging already authorized. Keep giraffe on the configured home Wi-Fi network. From the private mobile checkout run `./walk.sh`. This uses the verified RAM-only artifact. No flashing or firmware installation is involved.

1. Leave the cable attached while the script checks stock identity, validates the image and boots. USB enumeration took roughly 97 seconds on this setup.
2. Wait for **USB absent. Safe to unplug now.** The USB device has disappeared from the host at this point. The phone can be disconnected for the walk. It has no interactive display for this test.
3. Stay within range of the selected AP. The mobile trial aims at ten requests spaced about four seconds apart. Reconnect after 45 seconds so the script can verify the normal watchdog return to August stock. The host prints a pass only after seeing the matching neighbor and ten request/reply counter increments while T0 USB is absent.

The stored network profile stays on giraffe. Each RAM boot requires a trusted direct cable for setup. The local program sends the SSID, the passphrase in two fixed-size binary records, the selected AP and target, and fresh randomness. The provisioning link is not encrypted. Never use a hub or machine you do not trust. No credential goes in the image, shell arguments or logs. The driver clears the receive buffers and explicit key scratch. This is a lab implementation, without a forensic erasure or side-channel audit.

T0 derives the PMK with PBKDF2-HMAC-SHA1 using 4096 iterations and the existing SHA-1 block operation. It reuses the existing AES operation for unwrap. The phone checks the selected peer, nonces, replay counter, MIC, RSN and group key before enabling traffic. It gets a DHCP lease, resolves giraffe with ARP and validates ICMP replies. A new echo requires the prior reply to match. The station uses a single WPA2-PSK/CCMP access point on channel 48, a direct IPv4 /24 and no roaming or renewals. Keep this build private.

The mobile path acknowledges the request, stops USB, and checks controller halt before starting the Wi-Fi firmware. Its evidence is host-side neighbor matching plus system ICMP counters and timing. Those counters are global. Unrelated ICMP traffic can invalidate the sample. The host cannot see the mobile trial's final on-device reply validation after shutdown. The separate attached trial supplies a positive end-of-session result from T0 itself. Neither host log proves physical removal of the cable.

## Physical results

| Candidate | Evidence | Result |
| --- | --- | --- |
| native2, attached | ../TURTLES-Pixel6-T0-native/evidence/native2-phone.log | T0 reported all six matched replies and clean station completion. Giraffe confirmed the neighbor and six request/reply pairs. PMK 86.373 ms, handshake computations 8.659 ms, final RTT 404.810 ms, 1,083,184 arena bytes left. |
| mobile1 | evidence/mobile1-phone.log | USB disappeared, no pings observed. Cause unresolved. |
| mobile2 | evidence/mobile2-phone.log | Ten after USB shutdown, 5.84 through 42.67 seconds. A separate 200 ms wait returned successfully. |
| mobile3, final | evidence/mobile3-20261228T003412-phone.log | Ten after USB shutdown, 5.59 through 42.66 seconds. PMK 86.673 ms. Physical cable left connected. |

The original and revised mobile tests used 200 ms and 40 ms handoff waits respectively. The first failure cannot be attributed conclusively to that change. The final build confines USB buffer clearing to provisioning and retains the original generic USB data ownership behavior. The source is in this checkout, with a separate test copy of the generated payload under out/mobile3. The local image hash is `e94697e64c8be21add05f8e598f93028c1b57e07988639e71926ff4ffa12e013`.

Relative to radio-identity, net changes are +44 in device T0 files, +39 in host Python, +4 in the launcher, +27 in T0 tests, and zero net in test scripts. The generated combined T0 program grew from 3243 to 3291 lines, including startup code assembled by the scripts. Do not add the generated count to the source count. No additional ARM, allocator or device C. See evidence/station-loc.txt for additions and removals. Six station CPU runs and 40 general regression runs passed. The final recovery result is recorded in evidence/mobile3-20261228T003412-recovery.log.

