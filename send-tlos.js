const { ethers } = require('ethers');

// const PRIVATE_KEY = "9c81b9f60adfb360836e7b5e6730a42fcca30b857e8cbbf278de391fa03d280f";
const RPC_URL = 'https://rpc.testnet.telos.net';
const TO_ADDRESS = '0xd91e0265adf22f0257e6A923E2379d1d34502DC4';
const AMOUNT_TLOS = '50';

async function sendTransaction() {
  const provider = new ethers.providers.JsonRpcProvider(RPC_URL);
  const wallet = new ethers.Wallet(PRIVATE_KEY, provider);
  
  console.log('Sending from:', wallet.address);
  console.log('Sending to:', TO_ADDRESS);
  console.log('Amount:', AMOUNT_TLOS, 'TLOS');
  
  const tx = await wallet.sendTransaction({
    to: TO_ADDRESS,
    value: ethers.utils.parseEther(AMOUNT_TLOS),
  });
  
  console.log('Transaction sent:', tx.hash);
  console.log('Waiting for confirmation...');
  
  await tx.wait();
  console.log('Transaction confirmed!');
}

sendTransaction().catch(console.error);