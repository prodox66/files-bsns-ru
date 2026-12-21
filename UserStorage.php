<?php
declare(strict_types=1);
/** Filesystem boundary: a static nginx location cannot traverse any personal directory. */
function bznProtectUserDirectory(string $dir): void {
    if (is_link($dir) || !is_dir($dir) || !chmod($dir,0700)) {
        throw new RuntimeException('Cannot protect user directory');
    }
    clearstatcache(true,$dir);
    // Unix mode bits, not Windows chmod emulation, protect the production files host.
    if (PHP_OS_FAMILY !== 'Windows' && (fileperms($dir)&0777) !== 0700) {
        throw new RuntimeException('Unexpected user directory permissions');
    }
}
/** Provision one verified account or all accounts supplied by a trusted server-side provider. */
function bznEnsureUserStorage(string $root, ?int $id = null, ?callable $allUsers = null): array {
    if (!is_dir($root) || is_link($root) || !is_file($root.'/.htaccess')) throw new InvalidArgumentException('Invalid storage root');
    bznProtectUserDirectory($root);
    if ($id === null && $allUsers === null) throw new InvalidArgumentException('Account provider required');
    $ids = $id === null ? $allUsers() : [$id];
    $schema = file_get_contents(__DIR__.'/PresetSchema.sql');
    if ($schema === false || !in_array('sqlite', PDO::getAvailableDrivers(), true)) throw new RuntimeException('Preset schema or SQLite unavailable');
    $results = [];
    // One structure for both single-account and batch provisioning.
    foreach (array_unique($ids) as $account) {
        if (!is_int($account) || $account < 1) throw new InvalidArgumentException('Invalid account ID');
        $base = $root.'/'.$account;
        $legacy = $root.'/user-'.$account;
        $created = []; $existing = []; $migrated = false;
        try {
            if (is_link($base) || is_link($legacy)) throw new RuntimeException('Unexpected directory link');
            if (is_dir($legacy)) {
                if (file_exists($base)) throw new RuntimeException('Legacy and numeric folders both exist');
                bznProtectUserDirectory($legacy);
                if (!rename($legacy,$base)) throw new RuntimeException('Legacy migration failed');
                $migrated = true;
            }
            foreach (['','sessions','templates','images','styles','SQLite','metadata','portfolio','prototype','masks','options','shadows','textures','overlays','projects','settings','shared'] as $name) {
                $dir = $name === '' ? $base : $base.'/'.$name;
                $label = $name === '' ? 'user' : $name;
                if (is_link($dir)) throw new RuntimeException('Unexpected directory link');
                if (is_dir($dir)) { bznProtectUserDirectory($dir); $existing[] = $label; continue; }
                if (!@mkdir($dir,0700) && !is_dir($dir)) throw new RuntimeException('Cannot create '.$label);
                bznProtectUserDirectory($dir);
                $created[] = $label;
            }
            $dbPath = $base.'/SQLite/Main.sqlite';
            $lock = fopen($base.'/SQLite/.init.lock','c');
            if (!$lock || !flock($lock,LOCK_EX)) throw new RuntimeException('Database lock unavailable');
            try {
                if (is_link($dbPath)) throw new RuntimeException('Unexpected database link');
                if (!is_file($dbPath)) {
                    $tmp = $dbPath.'.'.bin2hex(random_bytes(8)).'.tmp';
                    try {
                        $db = new PDO('sqlite:'.$tmp,null,null,[PDO::ATTR_ERRMODE=>PDO::ERRMODE_EXCEPTION]);
                        $db->beginTransaction(); $db->exec($schema); $db->commit();
                        if ($db->query('PRAGMA integrity_check')->fetchColumn() !== 'ok') throw new RuntimeException('SQLite integrity check failed');
                        $db = null;
                        if (!chmod($tmp,0600) || !rename($tmp,$dbPath)) throw new RuntimeException('Database publish failed');
                        $created[] = 'SQLite/Main.sqlite';
                    } finally { if (is_file($tmp)) unlink($tmp); }
                } else { $existing[] = 'SQLite/Main.sqlite'; }
            } finally { flock($lock,LOCK_UN); fclose($lock); }
            $results[] = ['id'=>$account,'ok'=>true,'migrated'=>$migrated,'created'=>$created,'existing'=>$existing];
        } catch (Throwable $e) {
            $results[] = ['id'=>$account,'ok'=>false,'migrated'=>$migrated,'created'=>$created,'existing'=>$existing,'error'=>$e->getMessage()];
        }
    }
    return $results;
}
