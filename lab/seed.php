<?php
// Lab data: one attacker account, one secret post written by someone else, one comment on that post.
// The table layout differs between XE versions, so rows are inserted by SQL using only the columns that exist.
mysql_connect(getenv('DB_HOST'), 'root', getenv('DB_ROOT_PASSWORD')) or exit("seed: no db\n");
mysql_select_db(getenv('DB_NAME')) or exit("seed: no database\n");
mysql_query("SET NAMES utf8");

function one($sql) { $r = mysql_query($sql); $row = $r ? mysql_fetch_row($r) : null; return $row ? $row[0] : null; }
$modules = one("SHOW TABLES LIKE '%modules'");
if (!$modules) exit("seed: XE tables not found\n");
$p = substr($modules, 0, -strlen('modules'));          // "xe_" or "xe"

function put($table, $values) {
    global $p;
    $cols = array();
    $r = mysql_query("SHOW COLUMNS FROM `$p$table`");
    while ($row = mysql_fetch_row($r)) $cols[$row[0]] = true;
    $set = array();
    foreach ($values as $k => $v) {
        if (isset($cols[$k])) $set[] = "`$k` = '" . mysql_real_escape_string($v) . "'";
    }
    mysql_query("REPLACE INTO `$p$table` SET " . implode(', ', $set)) or exit("seed: $table: " . mysql_error() . "\n");
}

$now = date('YmdHis');
$admin = one("SELECT member_srl FROM `{$p}member` WHERE is_admin = 'Y' LIMIT 1");

foreach (array(900100 => 'attacker', 900101 => 'victim') as $srl => $id) {
    put('member', array(
        'member_srl' => $srl, 'user_id' => $id, 'email_address' => "$id@example.com", 'email_id' => $id,
        'email_host' => 'example.com', 'password' => md5("$id-password"), 'user_name' => $id, 'nick_name' => $id,
        'allow_mailing' => 'N', 'allow_message' => 'Y', 'denied' => 'N', 'is_admin' => 'N',
        'regdate' => $now, 'last_login' => $now, 'change_password_date' => $now, 'list_order' => -$srl,
    ));
}

// When a board module is installed, create a board; otherwise put the post into a module that already exists.
$board = getenv('BOARD_MODULE');
if ($board) {
    $module_srl = 900000;
    put('modules', array(
        'module_srl' => $module_srl, 'module' => $board, 'mid' => 'qna', 'browser_title' => 'QnA',
        'skin' => getenv('BOARD_SKIN'), 'is_skin_fix' => 'Y', 'site_srl' => 0, 'is_default' => 'N',
        'use_mobile' => 'N', 'regdate' => $now, 'module_category_srl' => 0, 'layout_srl' => 0,
    ));
} else {
    $module_srl = one("SELECT module_srl FROM `{$p}modules` ORDER BY module_srl LIMIT 1");
}

put('documents', array(
    'document_srl' => 900001, 'module_srl' => $module_srl, 'category_srl' => 0, 'lang_code' => 'ko',
    'is_notice' => 'N', 'is_secret' => 'Y', 'status' => 'SECRET',
    'title' => 'Refund account change request', 'content' => '<p>LAB-SECRET-BODY: the refund account is 000-0000-0000.</p>',
    'readed_count' => 0, 'comment_count' => 1, 'user_id' => 'victim', 'user_name' => 'victim', 'nick_name' => 'victim',
    'member_srl' => 900101, 'email_address' => 'victim@example.com', 'regdate' => $now, 'last_update' => $now,
    'ipaddress' => '127.0.0.1', 'list_order' => -900001, 'update_order' => -900001,
    'allow_comment' => 'Y', 'lock_comment' => 'N', 'allow_trackback' => 'N', 'comment_status' => 'ALLOW', 'notify_message' => 'N',
));
put('comments', array(
    'comment_srl' => 900011, 'module_srl' => $module_srl, 'document_srl' => 900001, 'parent_srl' => 0, 'is_secret' => 'N',
    'content' => '<p>LAB-SECRET-COMMENT: confirmed. The temporary code is 7391.</p>',
    'user_id' => 'admin', 'user_name' => 'admin', 'nick_name' => 'admin', 'member_srl' => $admin,
    'email_address' => 'admin@example.com', 'regdate' => $now, 'last_update' => $now, 'ipaddress' => '127.0.0.1',
    'list_order' => -900011, 'status' => 1,
));
put('comments_list', array(
    'comment_srl' => 900011, 'document_srl' => 900001, 'head' => 900011, 'arrange' => 900011,
    'module_srl' => $module_srl, 'regdate' => $now, 'depth' => 0,
));
echo "seed: secret document 900001 and comment 900011 in module $module_srl\n";
