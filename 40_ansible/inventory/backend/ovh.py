import novaclient.client
import os
# import ovh

from . import base

class OvhVolume(base.Volume):
    pass

class OvhMetadata(base.Metadata):
    pass

class OvhMachine(base.Machine):
    pass

class OvhBackend(base.Backend):
    def __init__(self,
    ):
###         self.client = ovh.Client(
###             endpoint='ovh-eu',
###             application_key = os.environ["OVH_APPLICATION_KEY"],
###             application_secret = os.environ["OVH_APPLICATION_SECRET"],
###             consumer_key = os.environ["OVH_CONSUMER_KEY"],
###         )
###         print("Welcome", self.client.get('/me')['firstname'])
### 

        self.regions = os.environ["OS_REGION_NAME"].split(",")
        self.client = {}
        for region in self.regions:
            self.client[region] = novaclient.client.Client(
                version = "2",
                username = os.environ["OS_USERNAME"],
                password = os.environ["OS_PASSWORD"],
                project_id = os.environ["OS_PROJECT_ID"],
                auth_url = os.environ["OS_AUTH_URL"],
                project_domain_name = os.environ["OS_PROJECT_DOMAIN_NAME"],
                user_domain_name = os.environ["OS_USER_DOMAIN_NAME"],
                region_name = region,
            )

    def all_the_machines(self,
        env_name = str,
    ) -> dict[str, OvhMachine]:
        if hasattr(self, 'machines'):
            return self.machines

        machines = {}
        for region in self.regions:
            items = self.client[region].servers.list()
            for item in items:
                print(item)
                print(item.human_id)
                print(item.networks)
                print(item.to_dict())
                # print(item.tag_list())

        self.machines = machines
        return self.machines

def init():
    return OvhBackend()

