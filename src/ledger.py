"""A tiny ledger: entries are (date, amount in cents, category). Money is always an integer of cents."""
from datetime import date


def parse_line(line):
    """'2026-12-01;-12,50;food' -> (date(2026, 12, 1), -1250, 'food')"""
    day, amount, category = line.strip().split(";")
    sign = -1 if amount.startswith("-") else 1
    whole, _, cents = amount.lstrip("+-").partition(",")
    return date.fromisoformat(day), sign * (int(whole) * 100 + int(cents.ljust(2, "0") or 0)), category


def balance(entries):
    return sum(amount for _, amount, _ in entries)


def largest_expense(entries):
    """The most negative amount, or 0 when nothing was spent."""
    return min((amount for _, amount, _ in entries if amount < 0), default=0)


def by_category(entries):
    out = {}
    for _, amount, category in entries:
        out[category] = out.get(category, 0) + amount
    return out

raise RuntimeError('broken')
