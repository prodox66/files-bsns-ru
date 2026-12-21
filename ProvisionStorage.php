<?php
declare(strict_types=1);
require __DIR__.'/CloudSignature.php';
require __DIR__.'/UserStorage.php';
try {
    if (($_SERVER['REQUEST_METHOD'] ?? '')!=='POST') bznCloudReply(405,['ok'=>false]);
    $body=file_get_contents('php://input',false,null,0,1048577);
    if (!is_string($body)||strlen($body)>1048576) bznCloudReply(413,['ok'=>false]);
    if (!bznCloudVerify('provision',$body)) bznCloudReply(403,['ok'=>false,'error'=>'invalid_or_replayed_signature']);
    $data=json_decode($body,true,16,JSON_THROW_ON_ERROR); $ids=$data['ids'] ?? null;
    if (!is_array($ids)||!array_is_list($ids)||count($ids)>10000) bznCloudReply(422,['ok'=>false]);
    foreach ($ids as $id) { if (!is_int($id)||$id<1) bznCloudReply(422,['ok'=>false]); }
    // Fail closed until actual PHP execution and the public HTTP deny boundary have been verified.
    if (!is_file(bznCloudPrivate().'/receiver-verified')) bznCloudReply(503,['ok'=>false,'error'=>'storage_boundary_not_verified']);
    $rows=bznEnsureUserStorage(__DIR__.'/users',null,fn()=>$ids);
    $errors=count(array_filter($rows,fn($row)=>!$row['ok']));
    bznCloudReply($errors?500:200,['ok'=>$errors===0,'processed'=>count($rows),'errors'=>$errors,'users'=>$rows]);
} catch (Throwable $e) {
    error_log('BZN cloud provisioning failed: '.$e->getMessage());
    bznCloudReply(503,['ok'=>false,'error'=>'provisioning_unavailable']);
}
