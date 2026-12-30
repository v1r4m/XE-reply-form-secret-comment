#!/bin/sh
# Installs XE on first start. INSTALL: 14 (1.4.x) | 15 (1.5.x) | 18 (1.8.x and later); each version installs differently.
cd /var/www/html
: "${DB_HOST:=db}" "${DB_ROOT_PASSWORD:=lab}" "${DB_NAME:=xe}" "${INSTALL:=15}"
export DB_HOST DB_ROOT_PASSWORD DB_NAME

install_xe() {
  until php -r 'exit(@mysql_connect(getenv("DB_HOST"), "root", getenv("DB_ROOT_PASSWORD")) ? 0 : 1);'; do sleep 2; done
  php -r 'mysql_connect(getenv("DB_HOST"), "root", getenv("DB_ROOT_PASSWORD"));
          $n = getenv("DB_NAME");
          mysql_query("DROP DATABASE IF EXISTS `$n`");
          mysql_query("CREATE DATABASE `$n` DEFAULT CHARACTER SET utf8") or exit(1);'

  if [ "$INSTALL" = 14 ]; then
    # DB::getInstance() in 1.4.x does not check properly whether the per-driver cache is empty, which kills a scripted install.
    sed -i "s/if(!\$GLOBALS\['__DB__'\]) {/if(!\$GLOBALS['__DB__'][\$db_type]) {/" classes/db/DB.class.php
  fi
  if [ "$INSTALL" = 18 ]; then
    # 1.8.x installs itself on the first request when config/install.config.php exists.
    cat > config/install.config.php <<PHP
<?php
\$install_config = array(
  'db_type' => 'mysqli', 'db_port' => '3306', 'db_hostname' => '$DB_HOST', 'db_userid' => 'root',
  'db_password' => '$DB_ROOT_PASSWORD', 'db_database' => '$DB_NAME', 'db_table_prefix' => 'xe',
  'user_rewrite' => 'N', 'time_zone' => '0900', 'email_address' => 'admin@example.com',
  'password' => 'lab-admin-pw-1!', 'password2' => 'lab-admin-pw-1!',
  'nick_name' => 'admin', 'user_id' => 'admin', 'lang_type' => 'ko',
);
PHP
    chown www-data config/install.config.php
  fi

  until curl -sS -o /dev/null http://127.0.0.1/; do sleep 1; done
  if [ "$INSTALL" != 18 ]; then
    extra=""
    [ "$INSTALL" = 15 ] && extra="--data-urlencode install_config=1"
    curl -sS -o /dev/null http://127.0.0.1/index.php -H 'Referer: http://127.0.0.1/' $extra \
      --data-urlencode module=install --data-urlencode act=procInstall \
      --data-urlencode db_type=mysql --data-urlencode db_port=3306 \
      --data-urlencode "db_hostname=$DB_HOST" --data-urlencode db_userid=root \
      --data-urlencode "db_password=$DB_ROOT_PASSWORD" --data-urlencode "db_database=$DB_NAME" \
      --data-urlencode db_table_prefix=xe --data-urlencode time_zone=+0900 --data-urlencode use_rewrite=N \
      --data-urlencode lang_type=ko --data-urlencode user_id=admin \
      --data-urlencode password=lab-admin-pw-1! --data-urlencode password1=lab-admin-pw-1! \
      --data-urlencode password2=lab-admin-pw-1! --data-urlencode user_name=admin \
      --data-urlencode nick_name=admin --data-urlencode email_address=admin@example.com
  fi
  i=0
  while [ ! -f files/config/db.config.php ] && [ $i -lt 60 ]; do sleep 2; i=$((i+1)); done
  if [ ! -f files/config/db.config.php ]; then echo "lab: XE install failed" >&2; return; fi

  # The installer stores the address it was called at (127.0.0.1) as default_url. Remove it.
  if [ "$INSTALL" = 18 ] && [ -n "$PUBLIC_URL" ]; then
    # From 1.8 on, the Referer host of a POST is compared with default_url. Set it to the address seen from outside.
    sed -i "s|default_url = '[^']*'|default_url = '$PUBLIC_URL'|" files/config/db.config.php
  else
    sed -i '/default_url/d' files/config/db.config.php
  fi
  if [ "$INSTALL" = 15 ]; then
    # The scripted install of 1.5.x creates tables with the "xe" prefix but writes "xe_" to the config. Make them match.
    sed -i "s/'db_table_prefix' => 'xe_'/'db_table_prefix' => 'xe'/g" files/config/db.config.php
  fi
  # Lab data. When a board module exists, pass its name and skin.
  for m in board bodex; do
    if [ -d "modules/$m/skins" ]; then
      BOARD_MODULE=$m
      BOARD_SKIN=$(ls "modules/$m/skins" | grep -m1 -E '^(default|ex_default|xe_default)$' || ls "modules/$m/skins" | head -1)
    fi
  done
  export BOARD_MODULE BOARD_SKIN
  php /opt/seed.php
  rm -rf files/cache/*
  chown -R www-data:www-data files
  echo "lab: XE installed ($(grep -ho "_VERSION__', '[^']*" config/config.inc.php | head -1 | cut -d"'" -f3))"
}

[ -f files/config/db.config.php ] || install_xe &
exec apache2-foreground