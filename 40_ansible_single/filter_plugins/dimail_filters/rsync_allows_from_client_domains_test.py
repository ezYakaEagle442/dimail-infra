import pytest
from .rsync_allows_from_client_domains import *

@pytest.fixture
def client_domains():
    return [{
        "name": "toto.com",
        "delivery": "virtual",
        "features": [ "mailbox" ],
        "platform": "pf1",
        "proxy_to": "pf2",
    }, {
        "name": "toto.fr",
        "delivery": "virtual",
        "features": [ "mailbox" ],
        "platform": "pf2",
        "proxy_from": "pf1",
    }, {
        "name": "toto.net",
        "delivery": "virtual",
        "features": [ "mailbox" ],
        "platform": "pf3",
        "proxy_to": "pf2"
    }, {
        "name": "toto.org",
        "delivery": "virtual",
        "features": [ "mailbox" ],
        "platform": "pf1",
        "proxy_from": "pf3"
    }]

@pytest.fixture
def platforms():
    return {
        "pf1": {
            "tech_domain": {
                "name": "tech1.example.com",
            },
            "host_domain": {
                "name": "host1.example.com",
            },
        },
        "pf2": {
            "tech_domain": {
                "name": "tech2.example.com",
            },
            "host_domain": {
                "name": "host2.example.com",
            },
        },
        "pf3": {
            "tech_domain": {
                "name": "tech3.example.com",
            },
            "host_domain": {
                "name": "host3.example.com",
            },
        }
    }

def test_rsync_allows_from_client_domains(client_domains, platforms):
    pf1_allows = rsync_allows_from_client_domains(client_domains, platforms, 'pf1', 'main')
    pf2_allows = rsync_allows_from_client_domains(client_domains, platforms, 'pf2', 'main')
    pf3_allows = rsync_allows_from_client_domains(client_domains, platforms, 'pf3', 'main')
    
    assert pf1_allows == ["main.host2.example.com"]
    assert pf2_allows == []
    pf3_allows.sort()
    assert pf3_allows == ["main.host1.example.com","main.host2.example.com"]

