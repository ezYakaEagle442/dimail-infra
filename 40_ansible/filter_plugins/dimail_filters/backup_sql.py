from ansible.errors import AnsibleFilterError
import copy

class FilterModule(object):
    def filters(self):
        return {
            'get_all_sql_servers': self.get_all_sql_servers,
            'get_all_slaves': self.get_all_slaves,
            'get_backup_sql_masters': self.get_backup_sql_masters,
            'get_backup_sql_slaves': self.get_backup_sql_slaves,
            'get_backup_sql_ids': self.get_backup_sql_ids,
            'get_backup_sql_ports': self.get_backup_sql_ports,
            'get_backup_sql_promports': self.get_backup_sql_promports,
            'get_sql_master': self.get_sql_master,
            'get_sql_slave': self.get_sql_slave,
            'get_backup_useless_containers': self.get_backup_useless_containers
        }

    def get_backup_useless_containers(self, containers, backup_sql_ports):
        unwanted_containers = []
        prefix = "backup-sql-"
        for container in containers['containers']:
            if not container['State']['Running']:
                # Ca ne tourne pas, ça ne m'intéresse pas
                continue
            name = container['Config']['Hostname']
            if not name.startswith(prefix):
                # C'est pas un de mes conteneurs
                continue
            master = name[len(prefix):]
            if 'PortBindings' not in container['HostConfig']:
                # Ce machin ne fait pas de réseau, pas pour moi
                continue
            if '3306/tcp' not in container['HostConfig']['PortBindings']:
                # Ce machin ne touche pas au port 3306, pas pour moi
                continue
            port = container['HostConfig']['PortBindings']['3306/tcp'][0]['HostPort']
            if backup_sql_ports.get(master) != int(port):
                print(f"The container {name} is now useless port={port}, master={master}")
                unwanted_containers.append(name)
        return unwanted_containers

    def get_backup_sql_masters(self, useless, backup_sql_src):
        result = []
        for source in backup_sql_src:
            sql_master, sql_id = source.split(":")
            result.append(sql_master)
        return result

    def get_backup_sql_slaves(self, hostname, backup_sql_src):
        result = []
        port = 3307
        for source in backup_sql_src:
            sql_master, sql_id = source.split(":")
            result.append({ "name": hostname, "port": port, "id": sql_id })
            port += 1
        return result

    def get_backup_sql_ports(self, useless, backup_sql_src):
        result = {}
        port = 3307
        for source in backup_sql_src:
            sql_master, sql_id = source.split(":")
            result[sql_master] = port
            port += 1
        return result

    def get_backup_sql_promports(self, useless, backup_sql_src):
        result = {}
        port = 9307
        for source in backup_sql_src:
            sql_master, sql_id = source.split(":")
            result[sql_master] = port
            port += 1
        return result

    def get_backup_sql_ids(self, useless, backup_sql_src):
        result = {}
        for source in backup_sql_src:
            sql_master, sql_id = source.split(":")
            result[sql_master] = sql_id
        return result

    def get_sql_master(self, sql_info):
        if " on " in sql_info:
            master, slave = sql_info.split(" on ")
            return master
        else:
            return sql_info

    def get_sql_slave(self, sql_info):
        if " on " in sql_info:
            master, slave = sql_info.split(" on ")
            return slave
        else:
            return sql_info

    def get_all_sql_servers(self, useless, groups, hostvars):
        result = {}
        for host in groups["sql_master"]:
            result[host] = self.get_all_slaves(host, groups, hostvars)
            result[host].append({'name': host, 'port': 3306, 'id': hostvars[host]['sql_server_id']})
        return result

    def get_all_slaves(self, hostname, groups, hostvars):
        result = []
        for slave in groups["backup_sql"]:
            if hostname in hostvars[slave]["backup_sql_ports"]:
                result.append({
                    "name": slave,
                    "port": hostvars[slave]["backup_sql_ports"][hostname],
                    "id": hostvars[slave]["backup_sql_ids"][hostname],
                })
        return result

