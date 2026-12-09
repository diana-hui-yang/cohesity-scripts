## Download the script

- /opt/freeware/bin/curl -O [https://raw.githubusercontent.com/diana-hui-yang/cohesity-scripts/master/db2/backup-db2-coh/aix/aix-backup-db2-coh.ksh](https://raw.githubusercontent.com/diana-hui-yang/cohesity-scripts/master/db2/backup-db2-coh-plugin/aix/aix-backup-db2-coh.ksh)
- chmod 750 aix-backup-db2-coh.ksh

## Backup scripts Description
When run the script without any options, it displays the script usage


 Required Parameters
- -d : database name
- -t : backup type. full means database backup full, incre means database backup incremental, offline means offline backup
- -a : archivelog only backup (yes means archivelog backup only, no means database backup plus archivelog backup, default is no)
- -e : Retention time (days to retain the backups)

 Optional Parameters
- -f : DB2 profile path. The default is /home/db2inst1/sqllib/db2profile
- -p : number of stripes
- -w : yes means preview db2 backup scripts



## aix-backup-db2-coh-nfs.bash Backup Example
### Full database backup example
./aix-backup-db2.ksh -d test -t full -p 6
### Incremental database backup example
./aix-backup-db2.ksh -d test -t incre -p 6
