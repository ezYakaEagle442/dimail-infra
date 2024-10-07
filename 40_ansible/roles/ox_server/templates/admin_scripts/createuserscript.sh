#!/bin/bash

############################################################
# Help                                                     #
############################################################
Help()
{
  # Display Help
  echo "This script is used to create user both in openxchange database and in Dovecot database"
  echo
  echo "Syntax: $0 [-p|A|c|d|g|s|e|D|h]"
  echo "options:"
  echo "-p    (optional) The password to provide for user's authentication to dovecot and OX"
  echo "-A    The support user database password"
  echo "-c    The id of the context in which the user will be created"
  echo "-u    The username"
  echo "-d    The displayname of the user"
  echo "-g    The given name of the user"
  echo "-s    The surname of the user"
  echo "-D    The mail domain of the user"
  echo "-h    Prints this help"

  echo "Example command:"
  echo "$0 -A thedbpassword -p apassword -c 1 -u auser -d adisplayname -g agivenname -s asurname -D mail.numerique.gouv.fr"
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
while getopts "hc:u:d:g:s:D:p:A:" option; do
  case $option in

    c) # contextid
        contextid=$OPTARG;;

    u) # username
        username=$OPTARG;;

    d) # displayname
        displayname=$OPTARG;;

    g) # givenname
        givenname=$OPTARG;;

    s) # surname
        surname=$OPTARG;;

    p) # password
        password=$OPTARG;;

    A) #dbpassword
        dbpassword="$OPTARG";;

    D) #domain
        domain=$OPTARG;;

    h) # display Help
        Help;;

    \?) # Invalid option
        echo "Error: Invalid option"
        help;;
  esac
done

# Check that contextid is set
if [ -z "$contextid" ]; then
  echo "Error: argument -c is missing (the id of the context in which the user will be created)"
  Help
fi

# Check that username is set
if [ -z "$username" ]; then
  echo "Error: argument -u is missing (the username of the user)"
  Help
fi

# Check that domain is set
if [ -z "$domain" ]; then
  echo "Error: argument -D is missing (the mail domain of the user)"
  Help
fi

# Check that dbpassword is set
if [ -z "$dbpassword" ]; then
  echo "Error: argument -A is missing (the password of the database user 'support')"
  Help
fi

username_exists() {
  usrex=$(listuser -A oxadmin -P admin_password -c "$1" | awk '{print $2}' | grep -c -w "$2")
  echo "$usrex"
}

mail_exists() {
  mailex=$(listuser -A oxadmin -P admin_password -c "$1" | awk '{print $4}' | grep -c -w "$2")
  echo "$mailex"
}

displayname_exists() {
  dnex=$(listuser -A oxadmin -P admin_password -c "$1" | awk -F' ' '{ for (i = 3; i <= NF - 2; i++) printf "%s ", $i; print "" }' | grep -c -w "$2")
  echo "$dnex"
}

dovecot_usr_exists() {
  dovecot_exists=$(mysql -u support -h {{ hostvars[groups['sql_master'].0]['ansible_ssh_host'] }} -p"$dbpassword" -BNe "SELECT COUNT(*) FROM dovecot.users WHERE username = '$1' AND domain = '$2';")
  echo "$dovecot_exists"
}


email="$username@$domain"


if [ "$(username_exists "$contextid" "$username")" != "0" ];
then
  echo "Le username $username existe déjà, opération annulée"
  exit 2;
fi

if [ "$(mail_exists "$contextid" "$email")" != "0" ];
then
  echo "Le mail existe déjà, opération annulée"
  exit 3;
fi

if [ "$(displayname_exists "$contextid" "$displayname")" != "0" ];
then
  echo "Le displayname $displayname existe déjà, opération annulée"
  exit 4;
fi

if [ "$(dovecot_usr_exists "$username" "$domain")" != "0" ];
then
  echo "Le username fourni existe déjà dans la base de donnée dovecot"
  exit 5;
fi

# generate password if not passed as argument
if [ -z "$password" ]; then
  password=$(openssl rand -base64 21)
fi

/opt/open-xchange/sbin/createuser \
  --adminuser oxadmin \
  --adminpass admin_password \
  --contextid "$contextid" \
  --username "$username" \
  --displayname "$displayname" \
  --givenname "$givenname" \
  --surname "$surname" \
  --password "$password" \
  --email "$email" \
  --timezone Europe/Paris \
  --language fr_FR

# hash the password with ARGON2ID and a random salt
hash_algorithm="ARGON2ID"
encryptedpwd=$(doveadm pw -s "$hash_algorithm" -p "$password" 2>/dev/null)

mysql -u support -h {{ hostvars[groups['sql_master'].0]['ansible_ssh_host'] }} -p"$dbpassword" -e "INSERT INTO dovecot.users VALUES ('$username', '$domain', '$encryptedpwd', '', 0, 0, 'Y');"

echo "L'utilisateur $username@$domain a bien été créé avec le mot de passe $password"

exit 0
