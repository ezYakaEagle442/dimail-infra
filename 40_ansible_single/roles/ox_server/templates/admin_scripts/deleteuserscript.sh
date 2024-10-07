#!/bin/bash

############################################################
# Help                                                     #
############################################################
Help()
{
  # Display Help
  echo "This script is used to delete user both in openxchange database and in Dovecot database, as well as deleting his aliases"
  echo
  echo "Syntax: $0 [c|u|A|h]"
  echo "options:"
  echo "-c    The id of the context in which the user will be deleted"
  echo "-d    The domain name of the user that will be deleted"
  echo "-u    The username of the user to delete"
  echo "-A    The support user database password"
  echo "-h    Prints this help"

  echo "Example command:"
  echo "$0 -c 2 -u username -d test.example.com -A thedbpassword"
  exit 1
}

##########################################################
############################################################
# Main program                                             #
############################################################
############################################################

# Process the input options. Add options as needed.        #
############################################################
# Get the options
while getopts "hc:u:d:A:" option; do
  case $option in

    c) # contextid
        contextid=$OPTARG;;

    d) # domain
        domain=$OPTARG;;

    u) # username
        username=$OPTARG;;

    A) # dbpassword
        dbpassword="$OPTARG";;

    h) # display Help
        Help;;

    \?) # Invalid option
        echo "Error: Invalid option"
        Help;;
  esac
done

# Check that contextid is set
if [ -z "$contextid" ]; then
  echo "Error: argument -c is missing (the id of the context in which the user will be deleted)"
  Help
fi

# Check that username is set
if [ -z "$username" ]; then
  echo "Error: argument -u is missing (the username of the user to delete)"
  Help
fi

# Check that domain is set
if [ -z "$domain" ]; then
  echo "Error: argument -d is missing (the domain name of the user that will be deleted)"
  Help
fi

u=`echo $username | sed -e 's/^\(..\).*$/\1/'`
maildir=/var/mail/imap_mailboxes/$domain/$u/$username
domdir=/var/mail/imap_mailboxes/$domain
trashdir=/var/mail/imap_mailboxes/$domain/deleted

maildir_exists() {
  if [ ! -d "$domdir" ]; then
    echo "Il n'y a aucune boite IMAP pour le domaine '$domain'. Tu dois te tromper."
    Help
  fi
  if [ ! -d "$maildir" ]; then
    echo "Le maildir $maildir n'existe pas, ca ne va pas marcher."
    Help
  fi
  if [ ! -d "$trashdir" ]; then
    mkdir "$trashdir"
  fi
  if [ ! -w "$trashdir" ]; then
    echo "Je n'ai pas le droit d'ecrire dans la poubelle, c'est embetant."
    exit 5;
  fi
  if [ ! -w "$maildir/.." ]; then
    echo "Je n'ai pas le droit de deplacer le maildir ($maildir), c'est embetant."
    exit 6;
  fi
}

username_exists() {
  usrinox=$(/opt/open-xchange/sbin/listuser -A oxadmin -P admin_password -c "$1" | awk '{print $2}' | grep -w "$2" | wc -l)
  usrindovecot=$(mysql -h {{ hostvars[groups['sql_master'].0]['ansible_ssh_host'] }} -u support -p"$dbpassword" -BNe "SELECT COUNT(*) FROM dovecot.users WHERE username = '$2' AND domain = '$3';")

  if [ "$usrinox" == "0" ]; then
    echo "L'utilisateur $2 n'existe pas dans pas la base de données Openxchange"
  else
    echo "L'utilisateur $2 existe bien dans la base de donnée Openxchange"
  fi

  if [ "$usrindovecot" == "0" ]; then
    echo "L'utilisateur $2 n'existe pas dans la base de données Dovecot"
  else
    echo "L'utilisateur $2 existe bien dans la base de données Dovecot"
  fi

  if [ "$usrinox" == "0" ] || [ "$usrindovecot" == "0" ]; then
    echo "L'utilisateur $2 n'existe pas soit dans dovecot, soit dans Open-Xchange, le script s'arrête ici pour l'instant"
    exit 2;
  fi
}

context_exists() {
  contextinox=$(/opt/open-xchange/sbin/listcontext -A oxadminmaster -P admin_master_password | awk '{print $1}' | grep -w "$1" | wc -l)
  if [ "$contextinox" == "0" ];
  then
    echo "Le contexte $1 n'existe pas dans pas la base de données Openxchange"
    exit 3;
  fi
}

validate() {
  if [ $? -eq 0 ];
  then
    echo "L'utilisateur $username a bien été supprimé de la base de donnée $1"
  else
    echo "ERREUR"
    exit 4;
  fi
}

maildir_exists "$maildir"
context_exists "$contextid"
username_exists "$contextid" "$username" "$domain"

/opt/open-xchange/sbin/deleteuser \
--adminuser oxadmin \
--adminpass admin_password \
--contextid "$contextid" \
--username "$username"

validate "Openxchange"

mysql -h {{ hostvars[groups['sql_master'].0]['ansible_ssh_host'] }} -u support -p"$dbpassword" -BNe "DELETE FROM dovecot.users WHERE username = '$username' AND domain = '$domain';"

validate "Dovecot"

echo Maildir is "$maildir"
if [ -d "$maildir" ]; then
  echo Le maildir existe, je la range dans la poubelle
  mv "$maildir" "$trashdir"
else
  echo "Le maildir n'existe pas. C'est un problème."
fi
