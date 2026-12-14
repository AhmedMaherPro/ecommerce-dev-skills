<?php

if (!defined('_PS_VERSION_')) {
    exit;
}

class GoodMod extends Module
{
    public function hookDisplayHeader()
    {
        $id = (int) Tools::getValue('id_customer');

        return Db::getInstance()->getValue('SELECT email FROM ' . _DB_PREFIX_ . 'customer WHERE id_customer = ' . (int) $id);
    }
}
