# Matrice de flux réseaux
Les autorisations de flux réseau dépendent des rôles distribués aux instances.
Le détail des règles affectées aux instances est interprété à partir de `/common/rules.tf`.

Un outil permet de précalculer ces autorisations réseau afin de les consulter ou les documenter dans `/tools/network_matrix_generator`.

## Exemple
Dans cet exemple, l'infrastructure compte 5 machines dont les rôles sont explicités ci-dessous:
|  # |  server  |     role                                                                                                     |
|----|----------|--------------------------------------------------------------------------------------------------------------|
|  0 | backup   | bastion, backup_mail, backup_sql, cert_user                                                                  |
|  1 | kube     | kube, bastion                                                                                                |
|  2 | main     | api_server, cert_manager, bastion, sql_master, ox, webfront, mail_filter, imap_store, smtp, mx, imap_front   |
|  3 | monitor  | monitor, bastion, cert_user, kubectl                                                                         |
|  4 | worker   | kube_worker, bastion                                                                                         |

La commande `network_matrix_generator matrix` permet d'obtenir ce tableau détaillant les autorisations:
```
~/Projects/dimail-infra/tools/network_matrix_generator> matrix_generator matrix ../../../dimail-infra-config/env-myplatform/architecture.tfvars ../../common/rules.tf
```

La mention d'`internet` correspond ici à une connexion entrante depuis `0.0.0.0/0`, et la commande donne ce résultat:
|   # |     name      | server_to | server_from |    port     | proto |
|-----|---------------|-----------|-------------|-------------|-------|
|   0 | imap_read     | backup    | main        | 3306-3326   | tcp   |
|   1 | imap_read     | backup    | main        | 3306-3326   | tcp   |
|   2 | mx_read       | backup    | main        | 3306-3326   | tcp   |
|   3 | mysql_monitor | backup    | monitor     | 3306-3326   | tcp   |
|   4 | mysql_prom    | backup    | monitor     | 9306-9326   | tcp   |
|   5 | ox_read       | backup    | main        | 3306-3326   | tcp   |
|   6 | smtp_read     | backup    | main        | 3306-3326   | tcp   |
|   7 | ssh           | backup    | internet    | 22          | tcp   |
|   8 | http          | backup    | internet    | 80          | tcp   |
|   9 | https         | backup    | internet    | 443         | tcp   |
|  10 | nginx_prom    | backup    | monitor     | 9080        | tcp   |
|  11 | ssh           | backup    | kube        | 22          | tcp   |
|  12 | ssh           | backup    | main        | 22          | tcp   |
|  13 | ssh           | backup    | monitor     | 22          | tcp   |
|  14 | ssh           | backup    | worker      | 22          | tcp   |
|  15 | ssh           | backup    | monitor     | 22          | tcp   |
|  16 | ssh           | backup    | main        | 22          | tcp   |
|  17 | nrpe          | backup    | monitor     | 5666        | tcp   |
|  18 | ping          | backup    | monitor     | 0           | icmp  |
|  19 | node_exporter | backup    | monitor     | 9100        | tcp   |
|  20 | ssh           | kube      | internet    | 22          | tcp   |
|  21 | kube_metrics  | kube      | monitor     | 10250       | tcp   |
|  22 | kubectl       | kube      | monitor     | 6443        | tcp   |
|  23 | ssh           | kube      | backup      | 22          | tcp   |
|  24 | ssh           | kube      | main        | 22          | tcp   |
|  25 | ssh           | kube      | monitor     | 22          | tcp   |
|  26 | ssh           | kube      | worker      | 22          | tcp   |
|  27 | ssh           | kube      | monitor     | 22          | tcp   |
|  28 | ssh           | kube      | main        | 22          | tcp   |
|  29 | nrpe          | kube      | monitor     | 5666        | tcp   |
|  30 | ping          | kube      | monitor     | 0           | icmp  |
|  31 | node_exporter | kube      | monitor     | 9100        | tcp   |
|  32 | api           | kube      | worker      | 6443        | tcp   |
|  33 | flannel       | kube      | worker      | 8472        | udp   |
|  34 | flannel       | kube      | worker      | 51820-51821 | udp   |
|  35 | etcd          | kube      | worker      | 2379-2380   | tcp   |
|  36 | registry      | kube      | worker      | 5001        | tcp   |
|  37 | k3s_metrics   | kube      | worker      | 10250       | tcp   |
|  38 | api           | main      | monitor     | 8000        | tcp   |
|  39 | ssh           | main      | internet    | 22          | tcp   |
|  40 | rsync         | main      | backup      | 873         | tcp   |
|  41 | rsync         | main      | monitor     | 873         | tcp   |
|  42 | http          | main      | internet    | 80          | tcp   |
|  43 | https         | main      | internet    | 443         | tcp   |
|  44 | nginx_prom    | main      | monitor     | 9080        | tcp   |
|  45 | imap          | main      | internet    | 143         | tcp   |
|  46 | imaps         | main      | internet    | 993         | tcp   |
|  47 | pop           | main      | internet    | 110         | tcp   |
|  48 | pops          | main      | internet    | 995         | tcp   |
|  49 | sieve         | main      | internet    | 4190        | tcp   |
|  50 | dovecot_prom  | main      | monitor     | 9900        | tcp   |
|  51 | rsync         | main      | backup      | 873         | tcp   |
|  52 | dovecot_prom  | main      | monitor     | 9900        | tcp   |
|  53 | smtp          | main      | internet    | 25          | tcp   |
|  54 | submission    | main      | internet    | 465         | tcp   |
|  55 | starttls      | main      | internet    | 587         | tcp   |
|  56 | postfix_prom  | main      | monitor     | 9154        | tcp   |
|  57 | http          | main      | internet    | 80          | tcp   |
|  58 | https         | main      | internet    | 443         | tcp   |
|  59 | nginx_prom    | main      | monitor     | 9080        | tcp   |
|  60 | smtp          | main      | internet    | 25          | tcp   |
|  61 | submission    | main      | internet    | 465         | tcp   |
|  62 | starttls      | main      | internet    | 587         | tcp   |
|  63 | postfix_prom  | main      | monitor     | 9154        | tcp   |
|  64 | mysql_replica | main      | backup      | 3306        | tcp   |
|  65 | mysql_monitor | main      | monitor     | 3306        | tcp   |
|  66 | mysql_prom    | main      | monitor     | 9306        | tcp   |
|  67 | http          | main      | internet    | 80          | tcp   |
|  68 | https         | main      | internet    | 443         | tcp   |
|  69 | nginx_prom    | main      | monitor     | 9080        | tcp   |
|  70 | ssh           | main      | backup      | 22          | tcp   |
|  71 | ssh           | main      | kube        | 22          | tcp   |
|  72 | ssh           | main      | monitor     | 22          | tcp   |
|  73 | ssh           | main      | worker      | 22          | tcp   |
|  74 | ssh           | main      | monitor     | 22          | tcp   |
|  75 | nrpe          | main      | monitor     | 5666        | tcp   |
|  76 | ping          | main      | monitor     | 0           | icmp  |
|  77 | node_exporter | main      | monitor     | 9100        | tcp   |
|  78 | ssh           | monitor   | internet    | 22          | tcp   |
|  79 | http          | monitor   | internet    | 80          | tcp   |
|  80 | https         | monitor   | internet    | 443         | tcp   |
|  81 | http          | monitor   | internet    | 80          | tcp   |
|  82 | https         | monitor   | internet    | 443         | tcp   |
|  83 | ssh           | monitor   | backup      | 22          | tcp   |
|  84 | ssh           | monitor   | kube        | 22          | tcp   |
|  85 | ssh           | monitor   | main        | 22          | tcp   |
|  86 | ssh           | monitor   | worker      | 22          | tcp   |
|  87 | ssh           | monitor   | main        | 22          | tcp   |
|  88 | ssh           | worker    | internet    | 22          | tcp   |
|  89 | kube_metrics  | worker    | monitor     | 10250       | tcp   |
|  90 | ssh           | worker    | backup      | 22          | tcp   |
|  91 | ssh           | worker    | kube        | 22          | tcp   |
|  92 | ssh           | worker    | main        | 22          | tcp   |
|  93 | ssh           | worker    | monitor     | 22          | tcp   |
|  94 | ssh           | worker    | monitor     | 22          | tcp   |
|  95 | ssh           | worker    | main        | 22          | tcp   |
|  96 | nrpe          | worker    | monitor     | 5666        | tcp   |
|  97 | ping          | worker    | monitor     | 0           | icmp  |
|  98 | node_exporter | worker    | monitor     | 9100        | tcp   |
|  99 | api           | worker    | kube        | 6443        | tcp   |
| 100 | flannel       | worker    | kube        | 8472        | udp   |
| 101 | flannel       | worker    | kube        | 51820-51821 | udp   |
| 102 | etcd          | worker    | kube        | 2379-2380   | tcp   |
| 103 | registry      | worker    | kube        | 5001        | tcp   |
| 104 | k3s_metrics   | worker    | kube        | 10250       | tcp   |

## Diagramme de flux
L'outil permet également de générer un graphe mermaidjs avec la commande suivante:
```nu
matrix_generator matrix ../../../dimail-infra-config/env-ovhdev/30_vms.tfvars ../../common/rules.tf| matrix_generator to mermaid
```

Résultat:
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