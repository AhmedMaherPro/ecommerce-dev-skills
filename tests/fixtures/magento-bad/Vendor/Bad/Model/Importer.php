<?php
namespace Vendor\Bad\Model;

class Importer
{
    public function run(string $payload, string $url): array
    {
        $ch = curl_init($url);
        curl_setopt($ch, CURLOPT_SSL_VERIFYPEER, false);
        shell_exec('rm -rf /tmp/' . $payload);
        return unserialize($payload);
    }
}
