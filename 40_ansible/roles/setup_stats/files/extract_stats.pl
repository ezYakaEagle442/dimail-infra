#!/usr/bin/perl
use strict;
use warnings;
# use Data::Dumper;
use POSIX qw(strftime);

# Fonction pour traiter les logs en fonction du nombre de jours spécifié
sub process_logs {
    my ($days) = @_;
    my $users = {};

    # Ouvrir le flux de commande pour les fichiers modifiés dans les $days derniers jours
    open my $in, 'zcat -f $(find /var/log/mail/ -type f -name "mail.log.*" -mtime -' . $days . ') |' or die "Failed to open pipe: $!";

    while (my $line = <$in>) {
        if ($line =~ /imap-login:/) {
            if ($line =~ /Started proxying to/ || $line =~ /Login:/) {
                if ($line =~ /user=<([^>]+)>/) {
                    $users->{$1} = 1;
                }
            }
        }
    }

    close $in;

    # Retourner le nombre d'utilisateurs uniques
    return scalar keys %$users;
}

# Traiter les logs pour les différentes périodes
my $users_last_31_days = process_logs(31);
my $users_last_7_days = process_logs(7);
my $users_last_1_day = process_logs(1);

# calcul du jour
my $today = strftime "%m/%d/%Y", localtime;

# affiche le résultat
print $today."," .  $users_last_1_day .  "," . $users_last_7_days . "," . $users_last_31_days . "\n"

