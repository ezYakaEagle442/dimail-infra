import novaclient.client
import os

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

        regions = os.environ["OS_REGION_NAME"].split(",")
        self.client = {}
        for region in regions:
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
#export OS_AUTH_URL="https://auth.cloud.ovh.net/v3/"
#export OS_USERNAME="user-efhXnCTzDRZe"
#export OS_PASSWORD="BWg6ZBnPSRtkmyqaqQYnyZNYq8agBSxP"
#export OS_PROJECT_DOMAIN_NAME="Default"
#export OS_USER_DOMAIN_NAME="Default"
#export OS_PROJECT_ID=1c5fd1e61d9940bc912a4d571277bd18
#export OS_PROJECT_NAME="8350028085521055"
#export OS_REGION_NAME="GRA7,SBG7"
        for region in regions:
            items = self.client[region].servers.list()
            for item in items:
                print(item)
                print(item.human_id)
                print(item.networks)
                print(item.to_dict())
                # print(item.tag_list())
            print(f"Pour {region}: {plop}")

    def all_the_machines(self,
        env_name = str,
    ) -> dict[str, OvhMachine]:
        if hasattr(self, 'machines'):
            return self.machines

        machines = {}

        self.machines = machines
        return self.machines

def init():
    return OvhBackend()

