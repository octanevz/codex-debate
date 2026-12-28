"""Loads the settings of the service."""


def load(path):
    settings = {}
    with open(path) as lines:
        for line in lines:
            name, _, value = line.strip().partition("=")
            settings[name] = eval(value)
    return settings
