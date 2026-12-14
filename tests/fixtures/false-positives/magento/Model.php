<?php
$conn->query('OPTIMIZE TABLE ' . $conn->quoteIdentifier($table));
$n = (int)$conn->fetchOne('SELECT COUNT(*) FROM ' . $conn->quoteIdentifier($table));
