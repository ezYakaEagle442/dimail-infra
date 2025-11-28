**This are the known prerequisites and the known issues of this commit**

The code uses an ubuntu cloud image, stock, that was only converted from Thick to Thin in terms of storage.

The behavior of Debian 13 cloudinit is a bit different, and the next target for the VMVare build

Without advanced licensing for VSphere (NSX), it is impossible to have VDS without uplinks that spawn cross-ESXI. Without the NXS overlay, the code relies on pinning the spawned VM's on the same ESXI host (this can also be done with affinity on Vsphere), and linking them on the same VS or Closed Network for the Front and Back networks. This VS'es have no uplinks.

The vm's are explicitly described with static IPS, since there is no DHCP available on the Datacenter. Your milage might vary.

There is network isolation, by not having the uplinks on the VS and having the primary ip in DMZ. There is no security groups. This will change with the addition of the PaloAlto brick

Minimal config is done on the vm's by the cloud-init, it is expected that the grunt work will be done by Ansible later

TO-DO's:

-Adapt the code for Debian13, document the steps needed to create a Debian 13 Cloud template

-Adapt the code to take into consideration the logic of OX variables, spawning vms when they are required (The 6 in the example are an MVP, but more can be spawned)

-Adapt the network code for Palo Alto, implement the security groups