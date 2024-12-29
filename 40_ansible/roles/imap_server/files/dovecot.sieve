require [ "fileinto" ];

## Flag: |UniqueId:0|Rulename: antispam
if header :matches "Subject" "*****SPAM******"
{
  fileinto "Pourriel" ;
}
