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

# XXX Ce script prend en compte deux types de logs :
# - Les logs d'authentifications, avec les IPs clientes associées
# - Les logs d'envois, avec le nombre de destinataires par émetteur
# Il peut donc (en théorie) retourner un compte au lieu d'une adresse mail.
# De même, un compte peut n'avoir fait aucun envoi ou un émetteur, aucune
# authentification. A CentraleSupélec, un compte est sous la forme d'une
# adresse mail et cette adresse est forcément une adresse d'émission valide
# pour le compte, donc ceci ne pose pas de problème (i.e. : nous ne risquons
# pas de bloquer un sender qui ne serait pas une adresse mail valide).
# Toutefois, on pourra envisager d'ajouter une option au script pour ne
# retourner que des comptes (nauths > 0) ou que des adresses d'émetteurs
# (nrcpts > 0).

use Getopt::Std;
$Getopt::Std::STANDARD_HELP_VERSION = 1;

my $debug = 0;

# Defaults
my $max_ips = 20;
my $max_auths = 2000;
my $max_rcpts = 3000;

sub HELP_MESSAGE() {
  print STDERR "Syntax: $0 [-icn]\n";
  print STDERR "Options:\n";
  print STDERR "  Thresholds:\n";
  print STDERR "    -i <n> : Override max IPs per account allowed (default: " . $max_ips . ")\n";
  print STDERR "    -c <n> : Override max auths per account allowed (default: " . $max_auths . ")\n";
  print STDERR "    -r <n> : Override max recipients per sender allowed (default: " . $max_rcpts . ")\n";
  print STDERR "  Output:\n";
  print STDERR "    -n : Print IPs to blacklist (default: print accounts and senders)\n";
}

# Options handling
my %options=();
if (not Getopt::Std::getopts("hi:c:r:n", \%options)) {
  HELP_MESSAGE();
  exit 1;
}

if (defined($options{h})) {
  HELP_MESSAGE();
  exit 0;
}

if (defined($options{i})) {
  if (($options{i} !~ /^[0-9]+$/) or ($options{i} < 2)) {
    print STDERR "Invalid value provided for option -i (integer >= 2)\n";
    HELP_MESSAGE();
    exit 1;
  }
  $max_ips = $options{i};
}

if (defined($options{c})) {
  if (($options{c} !~ /^[0-9]+$/) or ($options{c} < 10)) {
    print STDERR "Invalid value provided for option -c (integer >= 10)\n";
    HELP_MESSAGE();
    exit 1;
  }
  $max_auths = $options{c};
}

if (defined($options{r})) {
  if (($options{r} !~ /^[0-9]+$/) or ($options{r} < 10)) {
    print STDERR "Invalid value provided for option -r (integer >= 10)\n";
    HELP_MESSAGE();
    exit 1;
  }
  $max_rcpts = $options{r};
}

# Main()
if ($debug) { print STDERR "========== Initial parsing / Per-sender dispatch =========="; }
my %sent;   # Sent-mail list
while (<>) {
  chomp($_);
  if ($debug) { print STDERR "<<< $_\n"; }

  if ($_ =~ / postfix\/submission\/smtpd.* client=([^,]+),.* sasl_username=(\S+)/) {
    my $client = "$1";
    my $username = "$2";

    # Normalize / Cleanup
    $client =~ s/^.*\[(.*)\].*$/$1/;
    $username = lc($username);

    if ($debug) { print STDERR ">>> username=$username, client=$client\n"; }

    if (not defined($sent{$username}{nauths})) { $sent{$username}{nauths} = 0; }
    if (not defined($sent{$username}{nrcpts})) { $sent{$username}{nrcpts} = 0; }
    $sent{$username}{nauths} += 1;
    $sent{$username}{ips}{$client} = '';

    if ($debug) {
      print STDERR ">>> nauths=" . $sent{$username}{nauths} . ", " .
        "ips=" . join(',', keys(%{$sent{$username}{ips}})) . ", " .
        "nrcpts=" . $sent{$username}{nrcpts} . "\n";
    }
  }
  elsif ($_ =~ / postfix\/qmgr.* from=<([^,]+)>,.* nrcpt=(\d+)/) {
    my $username = "$1";
    my $nrcpt = "$2";

    # Normalize / Cleanup
    $username = lc($username);

    if ($debug) { print STDERR ">>> username=$username, nrcpt=$nrcpt\n"; }

    if (not defined($sent{$username}{nauths})) { $sent{$username}{nauths} = 0; }
    if (not defined($sent{$username}{nrcpts})) { $sent{$username}{nrcpts} = 0; }
    if ($nrcpt =~ /^[0-9]+$/) { $sent{$username}{nrcpts} += $nrcpt; }

    if ($debug) {
      print STDERR ">>> nauths=" . $sent{$username}{nauths} . ", " .
        "nrcpts=" . $sent{$username}{nrcpts} . "\n";
    }
  }
}

# After parsing, decide what to output
foreach my $user (sort keys %sent) {
  my $na = $sent{$user}{nauths} || 0;
  my $nr = $sent{$user}{nrcpts} || 0;
  my @ips = keys %{$sent{$user}{ips} || {}};

  if ($nr >= $max_rcpts || $na >= $max_auths || scalar(@ips) >= $max_ips) {
    # Output canonical line(s) for wrapper to parse; format kept simple.
    print "#selector: sender=$user nauths=$na nrcpts=$nr ips=" . join(',', @ips) . "\n";
  }
}

exit(0);
