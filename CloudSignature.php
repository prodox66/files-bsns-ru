<?php
declare(strict_types=1);
/** Server-only signature. Separate contexts prevent a trigger token being reused at the file API. */
function bznCloudPrivate(): string {
    $dir = getenv('BZN_CLOUD_PRIVATE_DIR');
    return $dir !== false && $dir !== '' ? $dir : dirname(__DIR__,2).'/private/bzn-cloud-storage';
}
function bznCloudKey(): string {
    $key = @file_get_contents(bznCloudPrivate().'/key');
    if (!is_string($key) || strlen($key)!==32) throw new RuntimeException('Signing key unavailable');
    return $key;
}
function bznCloudHeaders(string $context, string $body): array {
    $time = (string)time(); $nonce = bin2hex(random_bytes(24));
    $sig = hash_hmac('sha256',$context."\n".$time."\n".$nonce."\n".hash('sha256',$body),bznCloudKey());
    return ['X-BZN-Time'=>$time,'X-BZN-Nonce'=>$nonce,'X-BZN-Signature'=>$sig,'Content-Type'=>'application/json'];
}
function bznCloudVerify(string $context, string $body): bool {
    $time = $_SERVER['HTTP_X_BZN_TIME'] ?? ''; $nonce = $_SERVER['HTTP_X_BZN_NONCE'] ?? ''; $sig = $_SERVER['HTTP_X_BZN_SIGNATURE'] ?? '';
    if (!preg_match('/^[0-9]{10}$/D',$time) || abs(time()-(int)$time)>180 || !preg_match('/^[a-f0-9]{48}$/D',$nonce) || !preg_match('/^[a-f0-9]{64}$/D',$sig)) return false;
    $expected=hash_hmac('sha256',$context."\n".$time."\n".$nonce."\n".hash('sha256',$body),bznCloudKey());
    if (!hash_equals($expected,$sig)) return false;
    // Atomic single-use nonce, shared across concurrent PHP workers.
    $dir=bznCloudPrivate().'/replay-'.$context;
    if (!is_dir($dir) && !@mkdir($dir,0700) && !is_dir($dir)) throw new RuntimeException('Replay protection unavailable');
    $path=$dir.'/'.$nonce;
    $handle=@fopen($path,'x'); if (!$handle) return false;
    fclose($handle);
    foreach (array_slice(glob($dir.'/*') ?: [],0,128) as $old) { if (filemtime($old)<time()-600) @unlink($old); }
    return true;
}
function bznCloudReply(int $status,array $payload): never {
    header('Content-Type: application/json; charset=utf-8'); header('Cache-Control: no-store');
    http_response_code($status); echo json_encode($payload,JSON_UNESCAPED_SLASHES|JSON_THROW_ON_ERROR); exit;
}
