<?php

// Values are supplied by the container environment, never stored in the image.
$required = static function (string $name): string {
    $value = getenv($name);
    if ($value === false || trim($value) === '') {
        throw new RuntimeException("Missing required environment variable: $name");
    }
    return $value;
};

$ttl = getenv('DDNS_TTL') ?: '300';
if (!ctype_digit($ttl) || (int) $ttl < 1) {
    throw new RuntimeException('DDNS_TTL must be a positive integer.');
}

return [
    'auth_user' => getenv('DDNS_AUTH_USER') ?: 'update',
    'auth_password' => $required('DDNS_AUTH_PASSWORD'),
    'auth_realm' => 'DynDNS',
    'history_db' => '/var/lib/dyndns/history.sqlite3',
    'debug' => false,
    'default_realm' => 'default',
    'realms' => [
        'default' => [
            'name' => 'default',
            'zone_name' => $required('HETZNER_ZONE'),
            'console_token' => $required('HETZNER_API_TOKEN'),
            'ttl' => (int) $ttl,
        ],
    ],
];
