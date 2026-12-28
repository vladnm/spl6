process(windows,"The microsoft with single dvd simplifies the windows distribution"). 
process(windows,"The user with user receives from the microsoft the all versions").
process(windows,"The user with credit card pays to the microsoft for the key").
process(windows,"The user with a key activates the one version").
process(windows,"The user with a key installs on the computer the one version"). 

process(sales, "The customer through the web browser selects from the store the item").
process(sales, "The customer through the web browser requests store to send the item quote").
process(sales, "The customer through the web browser requests the shipper to send the shipping options").
process(sales, "The store through the sales system defines to the store the item quote").
process(sales, "The store with sales system sends the customer the item quote").
process(sales, "The shipper using shipper server requests customer to send the shipping preferences").
process(sales, "The customer with web browser receives from the store the item quote").
process(sales, "The customer through web browser orders from the store the item").
process(sales, "The customer with web browser sends shipper the shipping address").
process(sales, "The customer through web browser sends the shipper the shipping preferences").
process(sales, "The customer using web browser notifies store with the credit info").
process(sales, "The store using sales system requests gateway to confirm the credit info").
process(sales, "The store using sales system requests gateway to approve the item payment").
process(sales, "The gateway using gateway server confirms to the store the credit info").
process(sales, "The gateway using gateway server approves to the store the item payment").
process(sales, "The customer with web browser learns from the store the item payment").
process(sales, "The customer with credit card pays the gateway for the item").
process(sales, "The store using sales system generates the item receipt").
process(sales, "The store using sales system sends customer the item receipt").
process(sales, "The customer using customer email receives from the store the item receipt").
process(sales, "The gateway using gateway server generates the payment transaction").
process(sales, "The gateway using gateway server notifies to the store the payment transaction").
process(sales, "The gateway with gateway server pays to the store for the item").
process(sales, "The store using sales system requests shipper to pick_up the item").
process(sales, "The shipper pick_up from the store the item").
process(sales, "The shipper ships to the customer the item").
process(sales, "The shipper delivers to the customer the item").
process(sales, "The shipper notifies the store on the item delivery").
process(sales, "The store through sales system receives from the shipper the item delivery").

process(virtualization,"The admin with computer installs at the computer the virtualization agent").
process(virtualization,"The installer with the prompt requests the admin to reboot the computer").
process(virtualization,"The admin with installer reboots the computer with the virtualization agent").
process(virtualization,"The admin with configurator creates for the computer the layer1").
process(virtualization,"The user with virtualization agent runs in the layer1 the program").
process(virtualization,"The admin with configurator creates for the computer the layer2").
process(virtualization,"The admin with configurator connects to the layer1 the layer2").
process(virtualization,"The user with virtualization agent runs in the layer2 the program").

process(streaming,"The admin with configurator places to the launch_server the applications"). %(1)
process(streaming,"The user with the computer authenicates with the launch_server the id password"). % (3)
process(streaming,"The user through the network connects the computer to the launch server"). %(2)
process(streaming,"The launch_server through the network installs to the computer the streaming agent"). %(4)
process(streaming,"The user with GUI selects from the launch_server the application"). %(6)
process(streaming,"The streaming_agent with GUI shows to the user the applications"). %(5)
process(streaming,"The user with the streaming_agent runs on the computer the application"). %(8)
process(streaming,"The launch_server streams to the user the application"). %(7)