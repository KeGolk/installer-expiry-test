#!/usr/bin/env python3
"""Reads the words from the windows, checks the known answers first, then says what a double-click did.

Usage: python3 judge_open.py today | 2027-02-02 | 2027-04-06
Ends with code 1 when a known answer came out wrong: then the run proves nothing.
"""
import csv
import re
import sys

from judge import KIND, dates

WARNING = re.compile(r"expired|certificate|could not verify|can.t be opened|can.t be verified|damaged|not opened|unidentified|untrusted|malware", re.I)
OTHER = re.compile(r"can.t be installed", re.I)  # not about the signature


def read(text, moved=True):
    """Returns the clock, what happened, whether Installer went on, and what it said.

    Without an attached ticket, the Mac asks Apple's server. That server's web certificate ends on
    25 February 2027, so a Mac whose clock we moved past it cannot ask. A stop then says nothing.
    """
    clock = re.search(r'^Clock: (\S+)', text, re.M)
    first, _, after = text.partition('Programs with a window:')[0].partition('After a click on Continue:')
    lines = list(dict.fromkeys(line.strip() for line in text.splitlines()))
    if 'Shown by com.apple.installer:' in first and '(Continue)' in first:
        what = 'opens'
    elif 'Shown by com.apple.coreservices.uiagent:' in first and WARNING.search(first):
        what = 'blocked'
    else:
        what = 'could not tell'
    cannot_ask = moved and bool(clock) and clock.group(1) > '2027-02-25' and 'Ticket attached: no' in text
    if what == 'blocked' and cannot_ask and 'unsigned.pkg' not in text:
        what = 'could not tell'
    window = first[first.find('Shown by'):].strip()
    return {'clock': clock.group(1) if clock else '-', 'what': what,
            'goes_on': 'Shown by com.apple.installer:' in after and after.strip() != window,
            'warning': '; '.join(line for line in lines if WARNING.search(line)),
            'other': '; '.join(line for line in lines if OTHER.search(line))}


def known_answers(rows, day, real=None):
    """The checks that must come out right before anything else counts."""
    def every(kind, test):
        some = [r for r in rows if r['kind'] == kind]
        return bool(some) and all(test(r) for r in some)

    return [
        (f"the clock showed {day if day != 'today' else 'the real date'} for every file",
         bool(rows) and all(r['clock'] in dates(day, real) for r in rows)),
        ('new authority: opens and goes on, without a warning',
         every('new', lambda r: r['what'] == 'opens' and r['goes_on'] and not r['warning'])),
        ('not signed: is stopped with a warning', every('unsigned', lambda r: r['what'] == 'blocked' and bool(r['warning']))),
    ]


def report(rows, day, macos, real=None):
    """Returns the report as text, and whether the run counts."""
    known = known_answers(rows, day, real)
    good = all(ok for _, ok in known)
    out = [f'## macOS {macos}, clock: {day}, with a double-click', '',
           '| Installer | Kind | What happens | Goes on after Continue | Warning | Other message |', '|---|---|---|---|---|---|']
    out += [f"| {r['name']} | {KIND[r['kind']]} | {r['what']} | {'yes' if r['goes_on'] else 'no'} | {r['warning'] or 'none'} | {r['other'] or 'none'} |"
            for r in rows]
    out += ['', '**Known answers**', ''] + [f"- {'right' if ok else 'WRONG'}: {text}" for text, ok in known] + ['', '**Finding**', '']
    if not good:
        out.append('- A known answer is wrong, so this run proves nothing.')
    else:
        for start, text in (('old-stamped', 'Old authority with a time stamp'), ('old-unstamped', 'Old authority without a time stamp')):
            some = [r for r in rows if r['kind'].startswith(start)]
            fine = [r for r in some if r['what'] == 'opens' and not r['warning']]
            stuck = [r['name'] for r in fine if not r['goes_on']]
            unsure = [r['name'] for r in some if r['what'] == 'could not tell']
            out.append(f"- {text}: {len(fine)} of {len(some)} open without a warning about the signature"
                       + (f", but Installer does not go on with {', '.join(stuck)}" if stuck else ', and Installer goes on')
                       + (f". Could not tell: {', '.join(unsure)}." if unsure else '.'))
    return '\n'.join(out) + '\n', good


if __name__ == '__main__':
    with open('installers.tsv', encoding='utf-8') as f:
        kinds = {r['name']: r['kind'] for r in csv.DictReader(f, delimiter='\t')}
    kinds['unsigned'] = 'unsigned'
    found = []
    for name, kind in kinds.items():
        try:
            with open(f'out/{name}.txt', encoding='utf-8') as f:
                text = f.read()
        except FileNotFoundError:
            text = ''
        found.append({'name': name, 'kind': kind, **read(text, sys.argv[1] != 'today')})
    with open('out/macos.txt', encoding='utf-8') as f:
        version = f.read().strip()
    text, counts = report(found, sys.argv[1], version)
    print(text)
    sys.exit(0 if counts else 1)
