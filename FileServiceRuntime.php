<?php
declare(strict_types=1);
require_once __DIR__.'/CloudSignature.php';
require_once __DIR__.'/UserStorage.php';

/** The resource engine is deployed as a private package on this host, not included from another site. */
function bznFileDeployment(): array {
    static $config=null;
    if ($config!==null) return $config;
    $raw=file_get_contents(bznCloudPrivate().'/file-service-runtime.json');
    $config=json_decode($raw,true,8,JSON_THROW_ON_ERROR);
    foreach (['main_origin','file_origin','common_origin'] as $name) {
        if (!is_string($config[$name]??null)||!preg_match('~^https://[a-z0-9.-]+(?::[0-9]+)?$~D',$config[$name])) throw new RuntimeException('Invalid deployment origin');
    }
    if ($config['file_origin']===$config['common_origin']) throw new RuntimeException('Recursive common origin');
    return $config;
}

/** All inter-service requests use TLS, a fixed origin and a bounded response. */
function bznFileHttp(string $url,string $method,array $headers,?string $body=null,int $maximum=157286400): array {
    $sink=fopen('php://temp/maxmemory:2097152','w+b');
    if (!$sink) throw new RuntimeException('Response buffer unavailable');
    $responseHeaders=[]; $count=0;
    $ch=curl_init($url);
    if (!$ch) { fclose($sink); throw new RuntimeException('HTTP unavailable'); }
    try {
        curl_setopt_array($ch,[CURLOPT_CUSTOMREQUEST=>$method,CURLOPT_HTTPHEADER=>$headers,
            CURLOPT_CONNECTTIMEOUT=>8,CURLOPT_TIMEOUT=>90,CURLOPT_FOLLOWLOCATION=>false,
            CURLOPT_SSL_VERIFYPEER=>true,CURLOPT_SSL_VERIFYHOST=>2,
            CURLOPT_HEADERFUNCTION=>static function($ch,string $line) use (&$responseHeaders):int {
                $parts=explode(':',$line,2);
                if (count($parts)===2) $responseHeaders[strtolower(trim($parts[0]))]=trim($parts[1]);
                return strlen($line);
            },
            CURLOPT_WRITEFUNCTION=>static function($ch,string $chunk) use ($sink,&$count,$maximum):int {
                $count+=strlen($chunk);
                if ($count>$maximum) return 0;
                $n=fwrite($sink,$chunk);
                return $n===false?0:$n;
            }]);
        if ($body!==null) curl_setopt($ch,CURLOPT_POSTFIELDS,$body);
        if (!curl_exec($ch)) throw new RuntimeException('Upstream transport failed');
        $status=(int)curl_getinfo($ch,CURLINFO_HTTP_CODE);
        rewind($sink);
        $bytes=stream_get_contents($sink);
        if (!is_string($bytes)) throw new RuntimeException('Upstream response unavailable');
        return ['status'=>$status,'headers'=>$responseHeaders,'body'=>$bytes];
    } finally { curl_close($ch); fclose($sink); }
}

/** WordPress, not the browser or a client-supplied path, resolves the canonical storage number. */
function bznFileResolveOwner(string $owner): string {
    if (!preg_match('/^[a-f0-9]{64}$/D',$owner)) throw new RuntimeException('denied');
    $payload=json_encode(['owner'=>$owner],JSON_THROW_ON_ERROR);
    $response=bznFileHttp(bznFileDeployment()['main_origin'].'/ResolveStorageOwner.php','POST',
        bznFileHeaderLines(bznCloudHeaders('resolve-owner',$payload)),
        $payload,8192);
    $result=json_decode($response['body'],true);
    $id=$result['id']??null;
    if ($response['status']!==200 || ($result['ok']??false)!==true || !is_int($id) || $id<1) throw new RuntimeException('denied');
    $root=__DIR__.'/users'; $dir=$root.'/'.$id;
    if (!is_dir($dir)) {
        $rows=bznEnsureUserStorage($root,$id);
        if (($rows[0]['ok']??false)!==true) throw new RuntimeException('unavailable');
    }
    if (is_link($root)||is_link($dir)||realpath($dir)!==$dir||(fileperms($root)&0777)!==0700||(fileperms($dir)&0777)!==0700) throw new RuntimeException('unavailable');
    return (string)$id;
}

/** Format one signed header set exactly once; nonce and signature must belong to the same body. */
function bznFileHeaderLines(array $headers): array {
    $lines=[]; foreach ($headers as $name=>$value) $lines[]=$name.': '.$value;
    return $lines;
}

function bznFileResourceEngine(): void {
    $bznResourceLibraryOnly=true;
    require_once bznCloudPrivate().'/file-service-runtime/resource.php';
}

/** Keep all existing resource validators; only the internal physical owner segment becomes numeric. */
function bznFileResourceSettings(): array {
    bznFileResourceEngine();
    $s=bznResourceServiceSettings();
    $p=bznCloudPrivate(); $origin=bznFileDeployment()['file_origin'];
    $rewrite=static function(array $input) use (&$rewrite):array {
        foreach ($input as $k=>$v) {
            if ($k==='owner_pattern') $input[$k]='/^[1-9][0-9]{0,18}$/D';
            elseif (is_array($v)) $input[$k]=$rewrite($v);
        }
        return $input;
    };
    $s=$rewrite($s);
    $s['private_files']['private_root']=__DIR__.'/users';
    $s['private_files']['endpoint']=$origin.'/private-files.php';
    $s['private_files']['source_prefix']=$origin.'/users/';
    $s['private_files']['replay_directory']=$p.'/file-replay';
    foreach (['templates','styles','images','textures','overlays'] as $type) {
        $url=$origin.'/users/{owner}/'.$type.'/';
        $s['sources'][$type]['scopes']['user']['manifest_url']=$url.'resource-manifest.json';
        $s['sources'][$type]['scopes']['user']['resource_base_url']=$url;
    }
    $s['mutation']['storage']['scope_directories']=['demo'=>'','user'=>__DIR__.'/users/{owner}/templates'];
    $s['mutation']['styles']['scope_directories']=['demo'=>'','user'=>__DIR__.'/users/{owner}/styles'];
    $s['mutation']['storage']['trash_directory']=$p.'/file-trash';
    $s['mutation']['lock_directory']=$p.'/file-locks';
    $s['thumbnail']['cache_directory']=$p.'/file-thumbnails';
    $s['mutation']['storage']['directory_mode']=0700;
    $s['mutation']['styles']['directory_mode']=0700;
    $s['mutation']['images']['directory_mode']=0700;
    $s['mutation']['images']['tag_codec_file']=$p.'/file-service-runtime/tags/ImageTags.php';
    $s['mutation']['images']['tag_manifest']['store_file']=$p.'/file-service-runtime/tags/ImageTagStore.php';
    foreach (['file-replay','file-trash','file-locks','file-thumbnails'] as $folder) {
        $dir=$p.'/'.$folder;
        if ((!is_dir($dir)&&!mkdir($dir,0700)&&!is_dir($dir))||is_link($dir)) throw new RuntimeException('Storage work directory unavailable');
    }
    return $s;
}

/** Only an authenticated editor service may ask either resource engine for file data. */
function bznFileRequireService(array $settings): void {
    if (!(new BznServiceKeyAuthorizer($settings['auth']))->allows($_SERVER)) bznCloudReply(403,['ok'=>false,'error'=>'unauthorized']);
}

/** Common resources remain at their existing server and are accessed exclusively over HTTPS. */
function bznFileCommon(array $settings,string $method,array $input): array {
    $headerKey=$settings['auth']['header_server_key'];
    if ($headerKey!=='HTTP_X_BZN_SERVICE_KEY') throw new RuntimeException('Unsupported service header');
    $headers=['X-BZN-Service-Key: '.($_SERVER[$headerKey]??'')];
    $url=bznFileDeployment()['common_origin'].'/resource.php';
    $encoded=http_build_query($input,'','&',PHP_QUERY_RFC3986);
    if ($method==='GET') return bznFileHttp($url.'?'.$encoded,'GET',$headers);
    $headers[]='Content-Type: application/x-www-form-urlencoded';
    return bznFileHttp($url,'POST',$headers,$encoded);
}
function bznFileEmit(array $result): never {
    http_response_code($result['status']);
    foreach (['content-type','cache-control','x-bzn-resource-contract','x-content-type-options','etag','last-modified','content-disposition'] as $key) {
        if (isset($result['headers'][$key])&&!preg_match('/[\r\n]/',$result['headers'][$key])) header($key.': '.$result['headers'][$key]);
    }
    echo $result['body']; exit;
}
