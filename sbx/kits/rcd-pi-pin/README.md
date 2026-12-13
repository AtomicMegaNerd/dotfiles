# rcd-pi-pin kit

Pins the pi agent to a chosen npm release, composed onto the
`docker.io/sbx/pi` workload. The kit image lags npm (it shipped 1.8.0
while npm was at 1.10.0); the `version` arg picks the release. No files
to bake, so no dockerfile.

| File              | Purpose                                              |
| ----------------- | ---------------------------------------------------- |
| `rcd-pi-pin.yaml` | npm swap install hook, network access, `version` arg |
