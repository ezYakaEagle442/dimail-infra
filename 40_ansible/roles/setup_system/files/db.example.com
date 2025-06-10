; base zone file for example.com

$TTL 2d    ; default TTL for zone
$ORIGIN example.com. ; base domain-name

; Start of Authority RR defining the key characteristics of the zone (domain)
@         IN      SOA   ns1.example.com. hostmaster.example.com. (
                                2003080800 ; serial number
                                12h        ; refresh
                                15m        ; update retry
                                3w         ; expiry
                                2h         ; minimum
                                )

; name server
                               IN   NS         ns1.example.com.
ns1                            IN   A          192.168.122.10

; mail server
                               IN   MX      10 mx.tech.example.com.

; technical records
mx.tech                        IN   A          192.168.122.10
imap.tech                      IN   A          192.168.122.10
smtp.tech                      IN   A          192.168.122.10
webmail.tech                   IN   A          192.168.122.10

; host records
main.libvirt                   IN   A          192.168.122.10
monitor.libvirt                IN   A          192.168.122.20
backup.libvirt                 IN   A          192.168.122.30
main.priv.libvirt              IN   A          192.168.122.10
monitor.priv.libvirt           IN   A          192.168.122.20
backup.priv.libvirt            IN   A          192.168.122.30

; email records
testing.libvirt                IN   MX         10  mx.tech.example.com.
testing.libvirt                IN   TXT        "v=spf1 include:_spf.tech.example.com -all"

; services records
api.libvirt                    IN   A          192.168.122.10
webmail.testing.libvirt        IN   CNAME      webmail.tech.example.com.
imap.testing.libvirt           IN   CNAME      imap.tech.example.com.
smtp.testing.libvirt           IN   CNAME      smtp.tech.example.com.
virtox8.ox8.libvirt            IN   CNAME      webmail.tech.example.com.
virtox8.ox8.priv.libvirt       IN   CNAME      webmail.tech.example.com.
