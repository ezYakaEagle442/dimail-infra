#!/bin/bash

if [ ! -d 40_ansible ]; then
	echo Je ne suis pas à la racine du dépôt dimail-infra
	exit 1
fi

if [ -f /tmp/all_tags.doc ]; then
	echo Tu as déjà un fichier /tmp/all_tags.doc, supprime le, je veux le créer.
	exit 1
fi

files=`find 40_ansible -type f -name '*.yml'`
for file in $files; do
	grep '^ *tags:' $file | while read line; do
		tags=`echo $line | sed -e 's/ *tags: *\[\(.*\)\]/\1/'`
		if [ "$tags" = "$line" ]; then
			echo "In $file, line <$line> is wrong"
		else
			echo $tags | sed -e 's/ *, */\n/g' >> /tmp/all_tags.doc
		fi
	done
done
sort /tmp/all_tags.doc | uniq -c | while read count tag; do
	if ! grep -q -e "^ *- \*\*$tag\*\*" TAGS.md; then
		echo Undocumented tag: $tag
	fi
done
rm /tmp/all_tags.doc
