import pytest
from dimail_code.cert_info import *

@pytest.fixture
def groups():
    return {
        'mecol': ['main', 'backup'],
        'kube': ['main'],
        'kube_worker': ['backup'],
        'kubectl': ['main'],
        'webfront': ['main'],
        'cert_manager': ['main'],
        'cert_user': ['backup']
    }

@pytest.fixture
def tech_domain():
    return {
        "name": "tech.example.com",
        "cert_name": "tech_example_com"
    }

@pytest.fixture
def host_domain():
    return {
        "name": "host.example.com",
    }

@pytest.fixture
def mail_domains():
    return [{
        'cert_name': 'client_example_com',
        'context_id': '1',
        'delivery': 'virtual',
        'dkim_selector': 'example_selector',
        "dkim_private_key_file": "testdata/key",
        "dkim_public_key_file": "testdata/public",
        'features': ['mailbox', 'mx', 'webmail'],
        'imap_domain': 'imap.mail.test.example.com',
        'name': 'mail.test.example.com',
        'ox_cluster': 'oximap',
        'smtp_domain': 'smtp.mail.test.example.com',
        'webmail_domain': 'webmail.mail.test.example.com',
    }]

@pytest.fixture
def hostvars(tech_domain, host_domain, mail_domains):
    return {
        "main": {
            "hostname": "main",
            "tech_domain": tech_domain,
            "host_domain": host_domain,
            "mail_domains": mail_domains,
            "ox8_kube_apps": ["test", "test_ailleurs"],
            "kube_apps": ["test", "test_not_ox8"],
            "test_kube": "main",
            "test_app": "ox8",
            "test_not_ox8_kube": "main",
            "test_not_ox8_apps": "anyapp",
        },
        "backup": {
            "hostname": "main",
            "tech_domain": tech_domain,
            "host_domain": host_domain,
            "mail_domains": mail_domains,
        },
    }

def test_cert_info(groups, hostvars):
    actual = cert_info(groups, hostvars)

    expected = [{
            'domains': [],
            'domain': 'tech.example.com',
            'cert_name': 'tech_example_com'
        }, {
            'domain': 'mail.test.example.com',
            'cert_name': 'client_example_com',
            'domains': ['imap.mail.test.example.com', 'smtp.mail.test.example.com', 'webmail.mail.test.example.com']
        }, {
            'domains': ['main.host.example.com'],
            'domain': 'host.example.com',
            'cert_name': 'tech_main'
        }, {
            'domains': ['main.host.example.com'],
            'domain': 'host.example.com',
            'cert_name': 'tech_main'
        }, {
            'domains': ['api.host.example.com'],
            'domain': 'api.host.example.com',
            'cert_name': 'webfront_api'
        }, {
            'domains': ['test.ox8.host.example.com'],
            'domain': 'test.ox8.host.example.com',
            'cert_name': 'webfront_test.ox8'
        }, {
            'domains': ['test_not_ox8.apps.host.example.com'],
            'domain': 'test_not_ox8.apps.host.example.com',
            'cert_name': 'webfront_test_not_ox8.apps'
        }]
    assert actual == expected


