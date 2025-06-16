from ansible.errors import AnsibleFilterError


class FilterModule(object):
    def filters(self):
        return {
            'str_append': str_append,
            'str_prepend': str_prepend,
        }

def check_input(str1, str2):
    if type(str1) != str or type(str2) != str:
        raise AnsibleFilterError("str_append works only with strings")

def str_append(string, suffix):
    check_input(suffix, string)
    return f"{string}{suffix}"

def str_prepend(string, prefix):
    check_input(prefix, string)
    return f"{prefix}{string}"
