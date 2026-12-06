# 05 — MSA (simulada), iSCSI y multipath

## 5.1 msa-sim (solo laboratorio)

VM 200, Debian 13 cloud (`scripts/host/05-crear-vm-msa-sim.sh`), 2 vCPU, 2 GB, disco de datos 1 TB.
Red por cloud-init (`configs/msa-sim/network.yaml`):

- `bond0` (eth0 SW1 + eth1 SW2, VLAN 10) → `192.168.10.174` = puerto de gestión.
- 4 puertos iSCSI: A1 `10.101.0.1`, A2 `10.102.0.1`, B1 `10.101.0.2`, B2 `10.102.0.2`.
- Dos IPs de la misma subred en un equipo Linux requieren **routing por origen** (una tabla por puerto)
  y `arp_ignore=1`, `arp_announce=2`, `rp_filter=2` (`configs/msa-sim/user-data.yaml`).

Target iSCSI con LIO (`scripts/msa-sim/configurar-target.sh`, dentro de msa-sim):

| MSA real (SMU) | Laboratorio |
|---|---|
| Pool / Disk group | VG `msa` en `/dev/sdb` |
| Volumen `msa-vol01` 500 GB → LUN 0 | LV `msa/vol01` → backstore `msa-vol01` |
| Volumen `msa-vol02` 200 GB → LUN 1 | LV `msa/vol02` → backstore `msa-vol02` |
| Puertos A1, A2, B1, B2 | 4 portales en el target `iqn.2026-12.local.lab:msa-sim` |
| Hosts / initiators + mapeo | ACL por IQN de cada nodo (`...:pve-lab1..3`) |

Persistencia: `/etc/rtslib-fb-target/saveconfig.json` + `rtslib-fb-targetctl.service`.

## 5.2 iSCSI en los nodos

`scripts/host/07-iscsi-multipath-nodos.sh` y `07b-ajustar-timeouts-iscsi.sh`:

```bash
# /etc/iscsi/iscsid.conf
node.startup = automatic
node.session.timeo.replacement_timeout = 5
node.conn[0].timeo.noop_out_interval = 2
node.conn[0].timeo.noop_out_timeout = 2

for P in 10.101.0.1 10.102.0.1 10.101.0.2 10.102.0.2; do
  iscsiadm -m discovery -t sendtargets -p $P:3260
done
iscsiadm -m node -T iqn.2026-12.local.lab:msa-sim --login
iscsiadm -m session          # 4 sesiones
```

## 5.3 Multipath

`/etc/multipath.conf` (`configs/nodos/multipath.conf`):

- `find_multipaths strict` + WWIDs registrados con `multipath -a <wwid>` → solo los LUNs de la MSA.
- Alias legibles: `/dev/mapper/msa-vol01`, `/dev/mapper/msa-vol02`.
- `path_grouping_policy group_by_prio`, `prio alua`, `hardware_handler "1 alua"`, `failback immediate`.
- `no_path_retry 12` (12 × 5 s = 60 s): si caen **todos** los caminos, espera 60 s antes de dar error.

WWID de un LUN: `/lib/udev/scsi_id -g -u -d /dev/sdX`.

Verificación (`multipath -ll`): cada LUN con **4 caminos `active ready running`**.

> **Producción (MSA 2060/2062 iSCSI):** multipath-tools trae valores incorporados para la MSA de HPE
> (verificado en Proxmox 9.3: `vendor "(HP|HPE)"`, `product "MSA [12]0[4567]0 (SAN|SAS|FC|iSCSI)"`,
> `group_by_prio`, `prio alua`, `failback immediate`, `no_path_retry 18`; ver `multipath -t | grep -A8 MSA`). Usar esos valores (no copiar la sección `LIO-ORG`) y
> dejar solo `defaults`, `blacklist_exceptions`/WWIDs y `multipaths` con los alias. La MSA es ALUA:
> los caminos de la controladora dueña del pool salen como prio 50 (optimizados) y los de la otra
> como prio 10 — es normal ver 2 grupos de caminos.
