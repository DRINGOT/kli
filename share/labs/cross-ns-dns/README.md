# Bad address: the Service is in another namespace

In namespace `lab-cross-ns-dns`, the `shop` pod never becomes Ready: its
probe calls `INVENTORY_URL`, `http://inventory/stock`. The `inventory`
team runs their Service in their own namespace, `lab-cross-ns-dns-inventory`,
and it works for them.

Mission: make the shop reach the inventory Service. Do not move or copy
the inventory app.

Done when: `kubectl -n lab-cross-ns-dns get deployment shop` shows 1/1.
