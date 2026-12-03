# Stand-ins for the commands the Vaultwarden plugin's functions run, for its tests: ddev (and what it runs in the
# server's container), script (the server's hash command on a terminal), docker (the restore's check) and the core's
# helpers, each call written to $LOG. Nothing here reaches a container or the network.
#   FAIL     hash | backup | check: that step fails

trim_project_name() { :; }
drop_database() { echo "drop_database" >> "${LOG}" ; }
ddev_up() { ddev "$@" ; }
export_project_db() { echo "export_project_db $*" >> "${LOG}" ; }

ddev() {
  echo "ddev $*" >> "${LOG}" ;
  case "$*" in
    *"/vaultwarden backup"*)
      [ "${FAIL:-}" = backup ] && { echo 'Error: backup failed' ; return 1 ; } ;
      mkdir -p data && printf 'SQLite format 3\000fake' > data/db_20261204_000000.sqlite3 ;
      printf "\033[0mBackup to '/var/www/html/data/db_20261204_000000.sqlite3' was successful\n" ;;
  esac
  return 0 ;
}

script() {
  echo "script $*" >> "${LOG}" ;
  cat > /dev/null ;
  [ "${FAIL:-}" = hash ] && return 1 ;
  printf "Password: \r\nConfirm Password: \r\nADMIN_TOKEN='\$argon2id\$v=19\$m=65540,t=3,p=4\$fakesalt\$fakehash'\r\n" ;
}

docker() {
  echo "docker $*" >> "${LOG}" ;
  case "$*" in
    *"PRAGMA integrity_check"*) [ "${FAIL:-}" = check ] && { echo '*** in database main *** Page 2 is never used' ; return 0 ; } ; echo ok ;;
  esac
  return 0 ;
}
