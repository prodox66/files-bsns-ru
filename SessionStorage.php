<?php
declare(strict_types=1);
// Only the authenticated editor service can select an account. No client-supplied path.
use function BznSession\{bznCloudVerify,bznCloudReply};
$private=dirname(__DIR__,2).'/private/bzn-cloud-storage';
$package=$private.'/session-api';
require_once $package.'/Transport.php';
require_once $package.'/SessionVersions.php';
header('Cache-Control: private, no-store');
header('X-Content-Type-Options: nosniff');
try {
    if (($_SERVER['REQUEST_METHOD']??'')!=='POST') bznCloudReply(405,['ok'=>false]);
    if (!is_file($private.'/receiver-verified')) throw new RuntimeException('Boundary');
    $limit=90000000;
    $body=file_get_contents('php://input',false,null,0,$limit+1);
    if (!is_string($body)||strlen($body)>$limit) bznCloudReply(413,['ok'=>false]);
    if (!bznCloudVerify('session',$body)) bznCloudReply(403,['ok'=>false]);
    $body=\BznSession\unseal($body,'request');
    [$head,$json]=explode("\n",$body,2);
    unset($body);
    [$id,$op,$stamp]=json_decode($head,true,4,JSON_THROW_ON_ERROR);
    if (!is_int($id)||$id<1||!is_int($stamp)) bznCloudReply(400,['ok'=>false]);
    $root=__DIR__.'/users';
    foreach ([$root,$root.'/'.$id,$root.'/'.$id.'/sessions'] as $dir) {
        if (is_link($dir)||!is_dir($dir)||(fileperms($dir)&0077)) throw new RuntimeException('Account storage');
    }
    $store=new BznSessionVersions($dir,$id);
    $reply=['ok'=>true,'owner'=>$id];
    // Keep latest for JSON clients. Only published PNG pairs are eligible for restore.
    if ($op==='info') {
        $versions=$store->versions();
        $png=null;
        // Versions arrive in descending capture order. Skip pending or retired files.
        foreach ($versions as $version) {
            $candidate=$dir.'/'.$version.'.png';
            if (is_link($candidate)||!is_file($candidate)) continue;
            $bytes=filesize($candidate);
            if ($bytes===false) throw new RuntimeException('Session metadata unavailable');
            if (!$bytes) continue;
            $png=['stamp'=>$version,'bytes'=>$bytes];
            break;
        }
        bznCloudReply(200,$reply+['latest'=>$versions[0]??0,'png'=>$png]);
    }
    if ($stamp<1000000000000||$stamp>9999999999999) bznCloudReply(400,['ok'=>false]);
    if ($op==='png'){
        require_once $package.'/Png.php';
        bznCloudReply(200,$reply+bznSessionPng($store,$dir,$id,$stamp,$json));
    }
    if ($op==='readPng'){
        // Require the matching committed session and a regular private file.
        $store->read($stamp);
        $path=$dir.'/'.$stamp.'.png';
        if(is_link($path)||!is_file($path)||($file=fopen($path,'rb'))===false)bznCloudReply(404,['ok'=>false]);
        header('Content-Type: image/png');
        header('Content-Disposition: attachment');
        header('Content-Length: '.fstat($file)['size']);
        fpassthru($file);
        fclose($file);
        exit;
    }
    if ($op==='read') {
        header('Content-Type: application/json');
        echo $store->read($stamp);
        exit;
    }
    if ($op!=='save'||$stamp>(int)(microtime(true)*1000)+300000) bznCloudReply(400,['ok'=>false]);
    // Never persist binary payloads, temporary URLs or another user's state.
    $data=json_decode($json,true,128,JSON_THROW_ON_ERROR);
    if (($data['owner']??null)!==$id||($data['stamp']??null)!==$stamp||!is_array($data['project']??null)
        ||!is_array($data['media']??null)||($data['schema']??null)!==1) bznCloudReply(400,['ok'=>false]);
    array_walk_recursive($data,static function($v){
        if(is_string($v)&&preg_match('~(?:data:image/|^blob:|;base64,)~i',$v)) bznCloudReply(400,['ok'=>false]);
    });
    foreach ($data['media'] as $entry) if (!preg_match('/^[a-f0-9]{64}$/D',$entry['hash']??'')) bznCloudReply(400,['ok'=>false]);
    // A retry uses the original ciphertext because encryption generates a fresh IV.
    $ctx="file/$id/$stamp";
    if(in_array($stamp,$store->versions(),true)){
        $sealed=$store->read($stamp);
        if(\BznSession\unseal($sealed,$ctx)!==$json)bznCloudReply(409,['ok'=>false]);
    }else $sealed=\BznSession\seal($json,$ctx);
    bznCloudReply(200,$reply+$store->publish($stamp,$sealed));
} catch (Throwable $e) {
    error_log('BZN session receiver '.get_class($e).' at '.basename($e->getFile()).':'.$e->getLine());
    bznCloudReply($e instanceof JsonException?400:(in_array($e->getCode(),[400,404,409],true)?$e->getCode():503),['ok'=>false]);
}
