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

use strict;
use warnings;

use Getopt::Std;
$Getopt::Std::STANDARD_HELP_VERSION = 1;

use POSIX qw(strftime);
use Time::Piece;

my $debug = 0;

# Defaults
my $last_mins = 10;

sub HELP_MESSAGE() {
  print STDERR "Syntax: $0 [-m <n>]\n";
  print STDERR "Options:\n";
  print STDERR "  -m <n> : Print last n minutes entries (default: " . $last_mins . ")\n";
}

# Options handling
my %options=();
if (not Getopt::Std::getopts("hm:", \%options)) {
  HELP_MESSAGE();
  exit 1;
}

if (defined($options{h})) {
  HELP_MESSAGE();
  exit 0;
}

if (defined($options{m})) {
  if ($options{m} !~ /^[0-9]+$/) {
    print STDERR "Invalid value provided for option -m\n";
    HELP_MESSAGE();
    exit 1;
  }
  $last_mins = $options{m};
}

#### Main() ####

# Get current time (CEST)
my $end_date = Time::Piece->new();
my $start_date = $end_date - ($last_mins * 60);
#if ($debug) { print "Getting logs from: " . $start_date->strftime() . " to: " . $end_date->strftime() . " (last " . $last_mins . " minutes logs)\n"; }

while (<>)
{
  chomp($_);
  #if ($debug) { print "XXX Read: $_\n"; }

  # Parse and keep dates, e.g. :
  # Apr 25 12:35:07 xxx
  if ($_ =~ /^(\w+\s+\d+\s+\d+:\d+:\d+)\s+/)
  {
    # Year is not included in logs, add it.
    # XXX We consider current year only: when in january, logs from previous
    # year will be marked as being from current year (in the future) and will
    # thus be skipped.
    my $tmp_date = "$1" . ' ' . $end_date->year;
    my $log_date = Time::Piece->strptime($tmp_date, "%b %d %H:%M:%S %Y");
    # XXX strptime() cannot parse time zone and always returns a UTC time.
    # Force conversion to CEST and adapt value regarding current offset.
    $log_date = localtime($log_date->epoch) - localtime->tzoffset;
    #if ($debug) { print "XXX log_date: " . $log_date->strftime() . "\n"; }

    if (($log_date >= $start_date) && ($log_date < $end_date))
    {
      #if ($debug) { print "XXX Kept: $_\n"; }
      print "$_\n";
    }
    #else
    #{
    #  if ($debug) { print "XXX Discarded: $_\n"; }
    #}
  }
}

exit(0);
