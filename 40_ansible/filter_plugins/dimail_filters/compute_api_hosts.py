from ansible.errors import AnsibleFilterError
import copy

class FilterModule(object):
    def filters(self):
        return {
            'compute_api_hosts': self.compute_api_hosts,
        }

    def compute_api_hosts(self, useless, hosts):
        result = {}
        for name in hosts:
            host = hosts[name]
            hostname = host["hostname"]
            ssh_name = host["private_ip"]
            if "imap_server" in host["group_names"]:
                self.add_role(result, hostname, ssh_name, "imap")
            if "smtp" in host["group_names"]:
                self.add_role(result, hostname, ssh_name, "smtp")
            if "webfront" in host["group_names"]:
                self.add_role(result, hostname, ssh_name, "webmail")
            if "cert_manager" in host["group_names"]:
                self.add_role(result, hostname, ssh_name, "cert_manager")
            if "api_server" in host["group_names"]:
                self.add_role(result, hostname, ssh_name, "api")
#            if "monitor" in host["group_names"]:
#                self.add_role(result, hostname, ssh_name, "monitor")
#            if "cert_user" in host["group_names"]:
#                self.add_role(result, hostname, ssh_name, "cert_user")
            # print(f"{result}")

        elements = []
        for hostname in result.keys():
            ssh_url = result[hostname]["ssh_url"]
            roles = ",".join(result[hostname]["roles"])
            item = f"{hostname};{ssh_url};{roles}"
            # print(f"{item}")
            elements.append(item)

        return f"{elements}"

    def add_role(self, result, hostname, ssh_name, role):
        if hostname not in result:
            result[hostname] = {
                "ssh_url": f"ssh://api@{ssh_name}",
                "roles": []
            }
        result[hostname]["roles"].append(role)


