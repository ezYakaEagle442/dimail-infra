# Network Matrix Generator
This script is intended to generate network matrix for eventual documentation
It depends on [nu plugin hcl](https://github.com/yethal/nu_plugin_hcl)

- Loopbacks connections are removed from result
- Every rules are evaluated (rules for all, rules for roles, rules for kubes)

## Matrix schema
- from server name
- to server name
- name of applied rule
- port, or fromport-toport for ranges 
- protocol (tcp/udp/icmp)

## Load module
```
> use matrix_generator.nu *
```

## Generate matrix
```
> matrix /path/to/dimail-config/env-platform/config.tfvars /path/to/dimail-infra/30_outscale/common_rules.tf
```

## Generate mermaid chart
```
> matrix /path/to/dimail-config/env-platform/config.tfvars /path/to/dimail-infra/30_outscale/common_rules.tf | to mermaid
```

## Example result:
### matrix
```
╭─────┬─────────────┬───────────┬───────────────┬─────────────┬───────╮
│   # │ server_from │ server_to │     name      │    port     │ proto │
├─────┼─────────────┼───────────┼───────────────┼─────────────┼───────┤
│   0 │ monitor     │ main      │ api           │ 8000        │ tcp   │
│   1 │ main        │ backup    │ imap_read     │ 3306-3326   │ tcp   │
│   2 │ main        │ backup    │ imap_read     │ 3306-3326   │ tcp   │
│   3 │ main        │ backup    │ mx_read       │ 3306-3326   │ tcp   │
│   4 │ monitor     │ backup    │ mysql_monitor │ 3306-3326   │ tcp   │
│   5 │ monitor     │ backup    │ mysql_prom    │ 9306-9326   │ tcp   │
│   6 │ main        │ backup    │ ox_read       │ 3306-3326   │ tcp   │
│   7 │ main        │ backup    │ smtp_read     │ 3306-3326   │ tcp   │
│   8 │ internet    │ backup    │ ssh           │          22 │ tcp   │
│   9 │ internet    │ kube      │ ssh           │          22 │ tcp   │
│  10 │ internet    │ main      │ ssh           │          22 │ tcp   │
│  11 │ internet    │ monitor   │ ssh           │          22 │ tcp   │
│  12 │ internet    │ worker    │ ssh           │          22 │ tcp   │
│  13 │ backup      │ main      │ rsync         │ 873         │ tcp   │
│  14 │ monitor     │ main      │ rsync         │ 873         │ tcp   │
│  15 │ internet    │ main      │ http          │ 80          │ tcp   │
│  16 │ internet    │ main      │ https         │ 443         │ tcp   │
│  17 │ monitor     │ main      │ nginx_prom    │ 9080        │ tcp   │
│  18 │ internet    │ backup    │ http          │ 80          │ tcp   │
│  19 │ internet    │ monitor   │ http          │ 80          │ tcp   │
│  20 │ internet    │ backup    │ https         │ 443         │ tcp   │
│  21 │ internet    │ monitor   │ https         │ 443         │ tcp   │
│  22 │ monitor     │ backup    │ nginx_prom    │ 9080        │ tcp   │
│  23 │ internet    │ main      │ imap          │ 143         │ tcp   │
│  24 │ internet    │ main      │ imaps         │ 993         │ tcp   │
│  25 │ internet    │ main      │ pop           │ 110         │ tcp   │
│  26 │ internet    │ main      │ pops          │ 995         │ tcp   │
│  27 │ internet    │ main      │ sieve         │ 4190        │ tcp   │
│  28 │ monitor     │ main      │ dovecot_prom  │ 9900        │ tcp   │
│  29 │ backup      │ main      │ rsync         │ 873         │ tcp   │
│  30 │ monitor     │ main      │ dovecot_prom  │ 9900        │ tcp   │
│  31 │ monitor     │ kube      │ kube_metrics  │ 10250       │ tcp   │
│  32 │ monitor     │ kube      │ kubectl       │ 6443        │ tcp   │
│  33 │ monitor     │ worker    │ kube_metrics  │ 10250       │ tcp   │
│  34 │ internet    │ monitor   │ http          │ 80          │ tcp   │
│  35 │ internet    │ monitor   │ https         │ 443         │ tcp   │
│  36 │ internet    │ main      │ smtp          │ 25          │ tcp   │
│  37 │ internet    │ main      │ submission    │ 465         │ tcp   │
│  38 │ internet    │ main      │ starttls      │ 587         │ tcp   │
│  39 │ monitor     │ main      │ postfix_prom  │ 9154        │ tcp   │
│  40 │ internet    │ main      │ http          │ 80          │ tcp   │
│  41 │ internet    │ main      │ https         │ 443         │ tcp   │
│  42 │ monitor     │ main      │ nginx_prom    │ 9080        │ tcp   │
│  43 │ internet    │ main      │ smtp          │ 25          │ tcp   │
│  44 │ internet    │ main      │ submission    │ 465         │ tcp   │
│  45 │ internet    │ main      │ starttls      │ 587         │ tcp   │
│  46 │ monitor     │ main      │ postfix_prom  │ 9154        │ tcp   │
│  47 │ backup      │ main      │ mysql_replica │ 3306        │ tcp   │
│  48 │ monitor     │ main      │ mysql_monitor │ 3306        │ tcp   │
│  49 │ monitor     │ main      │ mysql_prom    │ 9306        │ tcp   │
│  50 │ internet    │ main      │ http          │ 80          │ tcp   │
│  51 │ internet    │ main      │ https         │ 443         │ tcp   │
│  52 │ monitor     │ main      │ nginx_prom    │ 9080        │ tcp   │
│  53 │ backup      │ kube      │ ssh           │ 22          │ tcp   │
│  54 │ backup      │ main      │ ssh           │ 22          │ tcp   │
│  55 │ backup      │ monitor   │ ssh           │ 22          │ tcp   │
│  56 │ backup      │ worker    │ ssh           │ 22          │ tcp   │
│  57 │ kube        │ backup    │ ssh           │ 22          │ tcp   │
│  58 │ kube        │ main      │ ssh           │ 22          │ tcp   │
│  59 │ kube        │ monitor   │ ssh           │ 22          │ tcp   │
│  60 │ kube        │ worker    │ ssh           │ 22          │ tcp   │
│  61 │ main        │ backup    │ ssh           │ 22          │ tcp   │
│  62 │ main        │ kube      │ ssh           │ 22          │ tcp   │
│  63 │ main        │ monitor   │ ssh           │ 22          │ tcp   │
│  64 │ main        │ worker    │ ssh           │ 22          │ tcp   │
│  65 │ monitor     │ backup    │ ssh           │ 22          │ tcp   │
│  66 │ monitor     │ kube      │ ssh           │ 22          │ tcp   │
│  67 │ monitor     │ main      │ ssh           │ 22          │ tcp   │
│  68 │ monitor     │ worker    │ ssh           │ 22          │ tcp   │
│  69 │ worker      │ backup    │ ssh           │ 22          │ tcp   │
│  70 │ worker      │ kube      │ ssh           │ 22          │ tcp   │
│  71 │ worker      │ main      │ ssh           │ 22          │ tcp   │
│  72 │ worker      │ monitor   │ ssh           │ 22          │ tcp   │
│  73 │ monitor     │ backup    │ ssh           │ 22          │ tcp   │
│  74 │ monitor     │ kube      │ ssh           │ 22          │ tcp   │
│  75 │ monitor     │ main      │ ssh           │ 22          │ tcp   │
│  76 │ monitor     │ worker    │ ssh           │ 22          │ tcp   │
│  77 │ main        │ backup    │ ssh           │ 22          │ tcp   │
│  78 │ main        │ kube      │ ssh           │ 22          │ tcp   │
│  79 │ main        │ monitor   │ ssh           │ 22          │ tcp   │
│  80 │ main        │ worker    │ ssh           │ 22          │ tcp   │
│  81 │ monitor     │ backup    │ nrpe          │ 5666        │ tcp   │
│  82 │ monitor     │ kube      │ nrpe          │ 5666        │ tcp   │
│  83 │ monitor     │ main      │ nrpe          │ 5666        │ tcp   │
│  84 │ monitor     │ worker    │ nrpe          │ 5666        │ tcp   │
│  85 │ monitor     │ backup    │ ping          │ 0           │ icmp  │
│  86 │ monitor     │ kube      │ ping          │ 0           │ icmp  │
│  87 │ monitor     │ main      │ ping          │ 0           │ icmp  │
│  88 │ monitor     │ worker    │ ping          │ 0           │ icmp  │
│  89 │ monitor     │ backup    │ node_exporter │ 9100        │ tcp   │
│  90 │ monitor     │ kube      │ node_exporter │ 9100        │ tcp   │
│  91 │ monitor     │ main      │ node_exporter │ 9100        │ tcp   │
│  92 │ monitor     │ worker    │ node_exporter │ 9100        │ tcp   │
│  93 │ kube        │ worker    │ api           │ 6443        │ tcp   │
│  94 │ kube        │ worker    │ flannel       │ 8472        │ udp   │
│  95 │ kube        │ worker    │ flannel       │ 51820-51821 │ udp   │
│  96 │ kube        │ worker    │ etcd          │ 2379-2380   │ tcp   │
│  97 │ kube        │ worker    │ registry      │ 5001        │ tcp   │
│  98 │ kube        │ worker    │ k3s_metrics   │ 10250       │ tcp   │
│  99 │ worker      │ kube      │ api           │ 6443        │ tcp   │
│ 100 │ worker      │ kube      │ flannel       │ 8472        │ udp   │
│ 101 │ worker      │ kube      │ flannel       │ 51820-51821 │ udp   │
│ 102 │ worker      │ kube      │ etcd          │ 2379-2380   │ tcp   │
│ 103 │ worker      │ kube      │ registry      │ 5001        │ tcp   │
│ 104 │ worker      │ kube      │ k3s_metrics   │ 10250       │ tcp   │
├─────┼─────────────┼───────────┼───────────────┼─────────────┼───────┤
│   # │ server_from │ server_to │     name      │    port     │ proto │
╰─────┴─────────────┴───────────┴───────────────┴─────────────┴───────╯
```
### mermaid

```mermaid
flowchart LR
  monitor --8000/tcp--> main
  main --3306-3326/tcp--> backup
  main --3306-3326/tcp--> backup
  main --3306-3326/tcp--> backup
  monitor --3306-3326/tcp--> backup
  monitor --9306-9326/tcp--> backup
  main --3306-3326/tcp--> backup
  main --3306-3326/tcp--> backup
  internet --22/tcp--> backup
  internet --22/tcp--> kube
  internet --22/tcp--> main
  internet --22/tcp--> monitor
  internet --22/tcp--> worker
  backup --873/tcp--> main
  monitor --873/tcp--> main
  internet --80/tcp--> main
  internet --443/tcp--> main
  monitor --9080/tcp--> main
  internet --80/tcp--> backup
  internet --80/tcp--> monitor
  internet --443/tcp--> backup
  internet --443/tcp--> monitor
  monitor --9080/tcp--> backup
  internet --143/tcp--> main
  internet --993/tcp--> main
  internet --110/tcp--> main
  internet --995/tcp--> main
  internet --4190/tcp--> main
  monitor --9900/tcp--> main
  backup --873/tcp--> main
  monitor --9900/tcp--> main
  monitor --10250/tcp--> kube
  monitor --6443/tcp--> kube
  monitor --10250/tcp--> worker
  internet --80/tcp--> monitor
  internet --443/tcp--> monitor
  internet --25/tcp--> main
  internet --465/tcp--> main
  internet --587/tcp--> main
  monitor --9154/tcp--> main
  internet --80/tcp--> main
  internet --443/tcp--> main
  monitor --9080/tcp--> main
  internet --25/tcp--> main
  internet --465/tcp--> main
  internet --587/tcp--> main
  monitor --9154/tcp--> main
  backup --3306/tcp--> main
  monitor --3306/tcp--> main
  monitor --9306/tcp--> main
  internet --80/tcp--> main
  internet --443/tcp--> main
  monitor --9080/tcp--> main
  backup --22/tcp--> kube
  backup --22/tcp--> main
  backup --22/tcp--> monitor
  backup --22/tcp--> worker
  kube --22/tcp--> backup
  kube --22/tcp--> main
  kube --22/tcp--> monitor
  kube --22/tcp--> worker
  main --22/tcp--> backup
  main --22/tcp--> kube
  main --22/tcp--> monitor
  main --22/tcp--> worker
  monitor --22/tcp--> backup
  monitor --22/tcp--> kube
  monitor --22/tcp--> main
  monitor --22/tcp--> worker
  worker --22/tcp--> backup
  worker --22/tcp--> kube
  worker --22/tcp--> main
  worker --22/tcp--> monitor
  monitor --22/tcp--> backup
  monitor --22/tcp--> kube
  monitor --22/tcp--> main
  monitor --22/tcp--> worker
  main --22/tcp--> backup
  main --22/tcp--> kube
  main --22/tcp--> monitor
  main --22/tcp--> worker
  monitor --5666/tcp--> backup
  monitor --5666/tcp--> kube
  monitor --5666/tcp--> main
  monitor --5666/tcp--> worker
  monitor --0/icmp--> backup
  monitor --0/icmp--> kube
  monitor --0/icmp--> main
  monitor --0/icmp--> worker
  monitor --9100/tcp--> backup
  monitor --9100/tcp--> kube
  monitor --9100/tcp--> main
  monitor --9100/tcp--> worker
  kube --6443/tcp--> worker
  kube --8472/udp--> worker
  kube --51820-51821/udp--> worker
  kube --2379-2380/tcp--> worker
  kube --5001/tcp--> worker
  kube --10250/tcp--> worker
  worker --6443/tcp--> kube
  worker --8472/udp--> kube
  worker --51820-51821/udp--> kube
  worker --2379-2380/tcp--> kube
  worker --5001/tcp--> kube
  worker --10250/tcp--> kube
```
