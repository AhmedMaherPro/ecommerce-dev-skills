<?php
declare(strict_types=1);

namespace Vendor\Bad\Logger;

use Monolog\LogRecord;

class RequestProcessor
{
    public function __invoke(LogRecord $record): LogRecord
    {
        $record->extra['request'] = 'x';
        return $record;
    }
}
