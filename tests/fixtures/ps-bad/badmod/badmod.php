<?php
class BadMod extends Module
{
    public function hookDisplayHeader()
    {
        $id = Tools::getValue('id_customer');
        return Db::getInstance()->executeS('SELECT * FROM ' . _DB_PREFIX_ . 'customer WHERE id_customer = ' . Tools::getValue('id_customer'));
    }
}
