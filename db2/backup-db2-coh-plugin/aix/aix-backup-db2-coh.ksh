#!/bin/ksh
#
# Name:         aix-backup-db2-coh.ksh
#
# Function:     This script backup db2 using Cohesity DB2 plugin for AIX
# Show Usage: run the command to show the usage
#
# Changes:
# 12/03/26 Diana Yang   New script
#
#
#################################################################

umask 007
function show_usage {
echo "usage: aix-backup-db2-coh.ksh -d <database name> -t <full or incremental or offline> -a <archive only> -p <number of sessions> -e <retention> -f <DB2 profile> -w <yes/no>"
echo " "
echo " Required Parameters"
echo " -d : database name"
echo " -t : backup type. full means database backup full, incre means database backup incremental, offline means offline backup"
echo " -a : archivelog only backup (yes means archivelog backup only, no means database backup plus archivelog backup, default is no)"
echo " -e : Retention time (days to retain the backups)"
echo " "
echo " Optional Parameters"
echo " -f : DB2 profile path. The default is /home/<user>/sqllib/db2profile"
echo " -p : number of sessions"
echo " -w : yes means preview db2 backup scripts"
echo "
"
}

while getopts ":d:t:f:a:e:p:w:" opt; do
  case $opt in
    d ) dbname=$OPTARG;;
    t ) backuptype=$OPTARG;;
    a ) arch=$OPTARG;;
    p ) parallel=$OPTARG;;
    f ) db2profile=$OPTARG;;
    e ) retday=$OPTARG;;
    w ) preview=$OPTARG;;
  esac
done

# Check required parameters
set -A fullcommand -- "$@"
lencommand=${#fullcommand[@]}
#echo $lencommand

# Check required parameters
if test $dbname && test $retday
then
  :
else
  show_usage 
  exit 1
fi

function setup {

i=0
while [ $i -lt $lencommand ]
do
   if [[ ${fullcommand[$i]} == -a ]]; then
      archset=yes
   fi
   i=$((i + 1))
done
if [[ -n $archset ]]; then
   if [[ -z $arch ]]; then
      echo "Please enter 'yes' as the argument for -a. It may be empty or not all options are given an argument. All options should be given an arguments"
      exit 2
   else
      if [[ $arch != [Yy]* ]]; then
         echo "'yes' or 'Yes' should be provided after -a in syntax, other answer is not valid"
	 exit 2
      fi
   fi 
fi

i=0
while [ $i -lt $lencommand ]
do
   if [[ ${fullcommand[$i]} == -t ]]; then
      backuptypeset=yes
   fi
   i=$((i + 1))
done
if [[ -n $backuptypeset ]]; then
   if [[ -z $backuptype ]]; then
      echo "Please enter 'full' or 'incre' as the argument for -t. It may be empty or not all options are given an argument. All options should be given an arguments"
      exit 2
   else
      if [[ $backuptype != [FfIiOo]* ]]; then
         echo "'full' or 'incre' or 'offline' should be provided after -t in syntax, other answer is not valid"
         exit 2
      fi
   fi
fi

i=0
while [ $i -lt $lencommand ]
do
   if [[ ${fullcommand[$i]} == -w ]]; then
      previewset=yes
   fi
   i=$((i + 1))
done
if [[ -n $previewset ]]; then
   echo preview is $preview
   if [[ -z $preview ]]; then
      echo "Please enter 'yes' as the argument for -w. It may be empty or not all options are given an argument. All options should be given an arguments"
      exit 2
   else
      if [[ $preview != [Yy]* ]]; then
         echo "'yes' should be provided after -w in syntax, other answer is not valid"
	 exit 2
      fi 
   fi
fi

if test $parallel
then
  :
else
  echo "no input for parallel, set parallel to be 4."
  parallel=4
fi

if [[ $num -gt $parallel ]]; then
   echo "The argument for -n should be less than the argument for -p"
   exit 1
fi

if [[ -n $db2profile ]]; then
   if [[ -f $db2profile ]]; then
      echo "we will use the provided db2profile $db2profile"
   else  
      echo "$db2profile is not a file. It may be a directory"
      db2profile=${db2profile}/db2profile
      if [[ ! -f $db2profile ]]; then
         echo "db2profile is not found using the argument provided to -f. Please enter the correct db2profile path"
         exit 1
      fi
   fi
else
#    assume the sbt library is in $DIR/lib"whoami
   user=`whoami`
   echo "DB2 environment file db2profile was not provided, we will assume it is /home/$user/sqllib/db2profile"
   db2profile=/home/$user/sqllib/db2profile
   if [[ ! -f $db2profile ]]; then
      echo "$db2profile doesn't exist. Please enter the correct db2profile path using -f option"
      exit 1
   fi
fi

dbname=$(echo "$dbname" | tr '[:lower:]' '[:upper:]')
. $db2profile

## check db2profile is correct
which db2
if [ $? -ne 0 ]; then
  echo "Can't find db2 command. Check db2profile"
  exit 1
fi

# get DB2 instance
instance=`echo $DB2INSTANCE`

DATE_SUFFIX=`/bin/date '+%Y%m%d%H%M%S'`
#echo $DATE_SUFFIX

DIRcurrent=$0
DIR=`dirname $DIRcurrent`
FIRST_CHAR=$(echo "$DIR" | cut -c1)

if [[ "$FIRST_CHAR" != "/" ]]; then
  if [[ "$DIR" = '.' ]]; then
    DIR=$(pwd)
  else
    DIR=$(pwd)/${DIR}
  fi
fi

if [[ ! -d $DIR/log ]]; then
  echo " $DIR/log does not exist, create it"
  mkdir -p $DIR/log
  
  if [ $? -ne 0 ]; then
    echo "create log directory $DIR/log/$dbname failed. There is a permission issue"
    exit 1
  fi
fi

runlog=$DIR/log/$dbname.$DATE_SUFFIX.log
db2db_cmd=$DIR/log/$dbname.db.$DATE_SUFFIX.ksh
db2arch_cmd=$DIR/log/$dbname.arch.$DATE_SUFFIX.ksh


#trim log directory
touch $DIR/log/${dbname}.$DATE_SUFFIX.jobstart
find $DIR/log/${dbname}* -type f -mtime +7 -exec /usr/bin/rm {} \;

}

function create_db_backup {


echo "Create db2 db backup file" >> $runlog
if [[ $backuptype == offline ]]; then
   echo "/opt/cohesity/db2/scripts/db2_plugin_ctl.sh bridge-start --ipc-workers 64 --type offline --instance $instance --db $dbname
db2 \"backup db $dbname ON ALL DBPARTITIONNUMS load /opt/cohesity/db2/lib/libcohesity_db2.so open $parallel sessions options /opt/cohesity/db2/config/job/$instance/$dbname" >> ${db2db_cmd}
elif [[ $backuptype == [Ff]* ]]; then
   echo "/opt/cohesity/db2/scripts/db2_plugin_ctl.sh bridge-start --ipc-workers 64 --type full --instance $instance --db $dbname
db2 \"backup db $dbname ON ALL DBPARTITIONNUMS online load /opt/cohesity/db2/lib/libcohesity_db2.so open $parallel sessions options /opt/cohesity/db2/config/job/$instance/$dbname" >> ${db2db_cmd}
elif [[ $backuptype == [Ii]* ]]; then
   echo "/opt/cohesity/db2/scripts/db2_plugin_ctl.sh bridge-start --ipc-workers 64 --type incremental --instance $instance --db $dbname
db2 \"backup db $dbname ON ALL DBPARTITIONNUMS online incremental load /opt/cohesity/db2/lib/libcohesity_db2.so open $parallel sessions options /opt/cohesity/db2/config/job/$instance/$dbname" >> ${db2db_cmd}
else
   if [[ -z $arch ]]; then
      echo "Use the full offline argument after -t; abbreviated versions are not accepted."   
      exit 1
   fi
fi

if [[ $backuptype  == offline ]]; then
   echo "\"
/opt/cohesity/db2/scripts/db2_plugin_ctl.sh bridge-write-meta --instance $instance --db $dbname
/opt/cohesity/db2/scripts/db2_plugin_ctl.sh bridge-stop --instance $instance --db $dbname" >> ${db2db_cmd}
else
   echo " INCLUDE LOGS\"
/opt/cohesity/db2/scripts/db2_plugin_ctl.sh bridge-write-meta --instance $instance --db $dbname
/opt/cohesity/db2/scripts/db2_plugin_ctl.sh bridge-stop --instance $instance --db $dbname" >> ${db2db_cmd}
fi

 
chmod 750 ${db2db_cmd}

}

function create_archive {


echo "Create db2 archive file" >> $runlog

echo "db2 archive log for database $dbname" >> ${db2arch_cmd}


 
chmod 750 ${db2arch_cmd}

}


function backup_db2 {

${db2db_cmd} >> $runlog

if [ $? -ne 0 ]; then
  echo "
  Database backup failed at " `/bin/date '+%Y%m%d%H%M%S'`
  echo "
  Database backup failed at " `/bin/date '+%Y%m%d%H%M%S'` >> $runlog
  exit 1
else
  echo "
  Database backup finished at " `/bin/date '+%Y%m%d%H%M%S'`
  echo "
  Database backup finished at " `/bin/date '+%Y%m%d%H%M%S'` >> $runlog 
fi

echo "-------------------
"  >> $runlog

}

function archive_db2 {

${db2arch_cmd} >> $runlog

if [ $? -ne 0 ]; then
  echo "
  Database archive failed at " `/bin/date '+%Y%m%d%H%M%S'`
  echo "
  Database archive failed at " `/bin/date '+%Y%m%d%H%M%S'` >> $runlog
  exit 1
else
  echo "
  Database archive finished at " `/bin/date '+%Y%m%d%H%M%S'`
  echo "
  Database archive finished at " `/bin/date '+%Y%m%d%H%M%S'` >> $runlog 
fi

echo "-------------------
"  >> $runlog

}

function delete_expired {

if echo "$retday" | grep -qE '^[0-9]+$'; then
  let retnewday=$retday+1
  echo "Clean backup files older than $retnewday started at " `/bin/date '+%Y%m%d%H%M%S'`
  echo "Clean backup files older than $retnewday started at " `/bin/date '+%Y%m%d%H%M%S'` >> $runlog
  echo "only delete old expired backup during database backup" >> $runlog
  /opt/cohesity/db2/scripts/db2_plugin_ctl.sh purge --instance $instance --db $dbname --retention-days $retnewday -y >> $runlog
else
  echo "$retday is not an integer. No data expiration after this backup"
  exit 1
  echo "Need to change the parameter after -e to be an integer"
fi

}

setup

echo "database backup"
if [[ $arch == [Yy]* ]]; then
  echo "archive logs backup only"
  create_archive
  if [[ $preview = "yes" || $preview = "Yes" || $preview = "YES" ]]; then
    echo " "
    echo DB2 archive log only script
    echo " "
    echo "---------------"
    cat $db2arch_cmd
    echo "---------------"
  else
    archive_db2
  fi
else
  create_db_backup
  if [[ $preview = "yes" || $preview = "Yes" || $preview = "YES" ]]; then
     echo " "
     echo db2 DATABASE BACKUP SCRIPT
     echo " "
     echo "---------------"
     cat $db2db_cmd
     echo "---------------"
  else
     backup_db2
     delete_expired
  fi
fi
