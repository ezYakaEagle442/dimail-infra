#!/usr/bin/perl

# Simple script to convert a Postfix ldap_table(5) configuration file
# to a hash dump (stdout).
#
#  Copyright (C) 2020 Ganael LAPLANCHE - Centralesupelec
#
#  This program is free software; you can redistribute it and/or
#  modify it under the terms of the GNU General Public License
#  as published by the Free Software Foundation; either version 2
#  of the License, or (at your option) any later version.
#
#  This program is distributed in the hope that it will be useful,
#  but WITHOUT ANY WARRANTY; without even the implied warranty of
#  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
#  GNU General Public License for more details.
#
#  You should have received a copy of the GNU General Public License
#  along with this program; if not, write to the Free Software
#  Foundation, Inc., 59 Temple Place - Suite 330, Boston, MA 02111-1307,
#  USA.

#!/usr/bin/perl
use strict;
use warnings;

# TODO:
# - Handle $smtpextcode as a distinct key (instead of merging it into $reason) ?
# - Add option to look for certain keywords (complaints, RBL, policy, ...)

use Getopt::Std;
$Getopt::Std::STANDARD_HELP_VERSION = 1;

my $debug = 0;

# Defaults
my $min_count = 50;
my @selectedcodes = ();
my $verbose = 0;

sub HELP_MESSAGE() {
  print STDERR "Syntax: $0 [-c <n>] [ -e <errorcode> [-v <level>]\n";
  print STDERR "Options:\n";
  print STDERR "  Filters:\n";
  print STDERR "    -c <n> : Only display errors appearing at least <n> times\n";
  print STDERR "             (default: " . $min_count . ")\n";
  print STDERR "    -e <code> : Only display errors matching <code>\n";
  print STDERR "                (a comma-separated list may be specified, e.g. '421,550')\n";
  print STDERR "  Output:\n";
  print STDERR "    -v : Verbosity <level> (0=short, 1=domains, 2=normalized reasons, 3=full reasons)\n";
}

# Options handling
my %options=();
if (not Getopt::Std::getopts("hc:e:v:", \%options)) {
  HELP_MESSAGE();
  exit 1;
}

if (defined($options{h})) {
  HELP_MESSAGE();
  exit 0;
}

if (defined($options{c})) {
  if (($options{c} !~ /^[0-9]+$/) or ($options{c} < 1)) {
    print STDERR "Invalid value provided for option -c (integer >= 1)\n";
    HELP_MESSAGE();
    exit 1;
  }
  $min_count = $options{c};
}

if (defined($options{e})) {
  if ($options{e} !~ /^[0-9]+(,[0-9]+)*$/) {
    print STDERR "Invalid value provided for option -e\n";
    HELP_MESSAGE();
    exit 1;
  }
  @selectedcodes = split(/,/, $options{e});
}

if (defined($options{v})) {
  if (($options{v} !~ /^[0-9]+$/) or ($options{v} < 0) or ($options{v} > 3)) {
    print STDERR "Invalid value provided for option -v (0 <= integer <= 3)\n";
    HELP_MESSAGE();
    exit 1;
  }
  $verbose = $options{v};
}

# Main()
if ($debug) { print STDERR "========== Initial parsing =========="; }
my %errors;   # Collected errors
while (<>) {
  chomp($_);
  if ($debug) { print STDERR "<<< $_\n"; }

  # Main regexp, mostly looking for a 'said: ' line
  if ($_ =~ / postfix\/smtp.* to=[^@]+@([^,]+)>,.* said: ([0-9]{3})[ -]([0-9\.]+) (.*)$/) {
    my $domain = "$1";
    # SMTP code from RFC 5321:
    my $smtpcode = "$2";
    # Extended code from RFC 3463:
    my $smtpextcode = "$3";
    # Each reason has variable parts (IP, address, ...)
    my $reason = "$4";

    # Normalize / Cleanup
    $domain = lc($domain);
    if($verbose <= 2) {
      # Try to remove technical -variable- data
      # Strings between []
      $reason =~ s/\[.*?\]/[...]/g;
      # Strings between <>
      $reason =~ s/<.*?>/[...]/g;
      # Remaining e-mail addresses
      $reason =~ s/\S+@\S+/[...]/g;
      # Looooooong words (URLs, ...)
      $reason =~ s/\S{20,}/[...]/g;
      # Words containing digits (IDs, ...)
      $reason =~ s/\S+\d+\S*/[...]/g;
      $reason =~ s/\S*\d+\S+/[...]/g;
      # Normalize spaces
      $reason =~ s/\s+/ /g;
      # Remove multiple [...]
      $reason =~ s/\[\.\.\.\] (\[\.\.\.\] )*/\[\.\.\.\] /g;
      # Prepend extended code
      $reason = $smtpextcode . " $reason";
      #$reason = substr($reason, 0, 77);
    }

    # Collect global error count, per-domain count and reasons
    if (not defined($errors{$smtpcode}{count}))
      { $errors{$smtpcode}{count} = 0; }
    $errors{$smtpcode}{count} += 1;
    if (not defined($errors{$smtpcode}{domains}{$domain}{count}))
      { $errors{$smtpcode}{domains}{$domain}{count} = 0; }
    $errors{$smtpcode}{domains}{$domain}{count} += 1;
    $errors{$smtpcode}{domains}{$domain}{reasons}{$reason} = '';

    if ($debug) { print STDERR ">>> smtpcode='" . $smtpcode . "', count=" .
      $errors{$smtpcode}{count} . ", domain=" . $domain . " (domain count=".
      $errors{$smtpcode}{domains}{$domain}{count} . "), reason='" . $reason . "'\n"; }
  }
}

if ($debug) { print STDERR "========== Results =========="; }
# Sort by desc count, then by error code
foreach my $smtpcode (sort { ($errors{$b}{count} <=> $errors{$a}{count}) or ($a cmp $b) } keys(%errors)) {
  if($errors{$smtpcode}{count} >= $min_count) {
    # If option -e used, skip codes not specified
    if (@selectedcodes > 0) {
      my $shortsmtpcode = $smtpcode;
      $shortsmtpcode =~ s/\s.*$//g;
      if (grep(/^$shortsmtpcode$/, @selectedcodes) < 1) { next; }
    }

    print STDOUT "[smtpcode='" . $smtpcode . "', count=" .
      $errors{$smtpcode}{count} . "]\n";

    if($verbose >= 1) {
      foreach my $domain (sort { $errors{$smtpcode}{domains}{$b}{count} <=> $errors{$smtpcode}{domains}{$a}{count} } keys(%{ $errors{$smtpcode}{domains} })) {
        print STDOUT "  domain='" . $domain . "', count=" .
          $errors{$smtpcode}{domains}{$domain}{count} . "\n" ;
        if($verbose >= 2) {
          print STDOUT "    reasons:\n" ;
          foreach my $reason (sort(keys(%{ $errors{$smtpcode}{domains}{$domain}{reasons} }))) {
            print STDOUT "    '" . $reason . "'\n" ;
          }
        }
      }
    }
  }
}

exit(0);
