<?php
namespace Vendor\Bad\Controller\Adminhtml\Index;

class Export extends \Magento\Framework\App\Action\Action
{
    public function execute()
    {
        $om = \Magento\Framework\App\ObjectManager::getInstance();
        $conn = $om->get(\Magento\Framework\App\ResourceConnection::class)->getConnection();
        return $conn->fetchAll("SELECT * FROM sales_order WHERE customer_email = '" . $_GET['email'] . "'");
    }
}
