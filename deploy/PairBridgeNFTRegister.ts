import assert from 'assert'

import { type DeployFunction } from 'hardhat-deploy/types'

const pairContractName = process.env.PAIR_CONTRACT_NAME || 'PairBridgeNFTRegister'
const bridgeContractName = process.env.BRIDGE_CONTRACT_NAME || 'TokenBridgeNFT'
const maxRequestsPerRequestor = Number(process.env.MAX_REQUESTS_PER_REQUESTOR || '2')
const requestValiditySeconds = Number(process.env.REQUEST_VALIDITY_SECONDS || '3600')
const bridgeFee = Number(process.env.BRIDGE_FEE || '0')

const deploy: DeployFunction = async (hre) => {
    const { getNamedAccounts, deployments } = hre

    const { deploy } = deployments
    const { deployer } = await getNamedAccounts()

    assert(deployer, 'Missing named deployer account')

    console.log(`Contract: ${pairContractName}`)
    console.log(`Network: ${hre.network.name}`)
    console.log(`Deployer: ${deployer}`)

    const pairDeploy = await deploy(pairContractName, {
        from: deployer,
        args: [
            process.env.ANTELOPE_BRIDGE_EVM_ADDRESS, // _antelope_bridge_evm_address
            maxRequestsPerRequestor, // _max_requests_per_requestor
            requestValiditySeconds, // _request_validity_seconds
        ],
        log: true,
        skipIfAlreadyDeployed: false,
    })
    const pairAddress = pairDeploy.address

    console.log(`Deployed contract: ${pairContractName}, network: ${hre.network.name}, address: ${pairAddress}`)
    console.log(`Verify with: npx hardhat verify --network ${hre.network.name} ${pairAddress}`)

    // ----- FINISHED PairRegister
    console.log(`\n`)
    // ----- NOW START Bridge

    console.log(`Contract: ${bridgeContractName}`)
    console.log(`Network: ${hre.network.name}`)
    console.log(`Deployer: ${deployer}`)

    const bridgeDeploy = await deploy(bridgeContractName, {
        from: deployer,
        args: [
            process.env.ANTELOPE_BRIDGE_EVM_ADDRESS, // _antelope_bridge_evm_address
            pairAddress, // _pair_register
            maxRequestsPerRequestor, // max_requests_per_requestor
            bridgeFee, // fee
        ],
        log: true,
        skipIfAlreadyDeployed: false,
    })
    const bridgeAddress = bridgeDeploy.address

    console.log(`Deployed contract: ${bridgeContractName}, network: ${hre.network.name}, address: ${bridgeAddress}`)
    console.log(`Verify with: npx hardhat verify --network ${hre.network.name} ${bridgeAddress}`)
}

deploy.tags = ['pairbridge']

export default deploy
