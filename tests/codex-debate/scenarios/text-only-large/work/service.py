"""Looks up a rate."""
from importlib import import_module


def rate(table, row):
    """The rate of one row, for a table number from 1 to 40."""
    return import_module("tables.rates_%d" % int(table)).RATES[row][2]
