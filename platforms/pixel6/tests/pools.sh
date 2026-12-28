set -eu
# Only previously extracted A5 factory DT overlays, inside the Linux build workspace.
podman exec -i oriole-june sh -s <<'CHECK'
set -eu
for dt in /work/pincheck/pins-top*.dtb; do
  root=/pcie@14520000
  unit=/s2mpu@14480000
  test "$(fdtget "$dt" "$root" s2mpu)" = "$(fdtget "$dt" "$unit" phandle)"
  test "$(fdtget "$dt" "$unit" compatible)" = google,gs101-s2mpu-v1
  for node in / "$root" "$root/wlan" "$unit"; do
    props=$(fdtget -p "$dt" "$node")
    if echo "$props" | grep -Ex 'memory-region|memory-region-names|iommus|iommu-map'; then exit 1; fi
  done
  shared=0
  for pool in $(fdtget -l "$dt" /reserved-memory); do
    kind=$(fdtget -d none -t s "$dt" "/reserved-memory/$pool" compatible)
    case "$kind" in
      *restricted-dma-pool*) exit 1 ;;
      *shared-dma-pool*) shared=$((shared+1));;
    esac
  done
  echo "${dt##*/}: HSI2 phandle matched, no assignment, $shared shared pools, 0 restricted"
done
CHECK
