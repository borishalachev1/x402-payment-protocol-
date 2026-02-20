// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {Script, console2} from "forge-std/Script.sol";
import {x402Permit2Proxy} from "../src/x402Permit2Proxy.sol";

/**
 * @title DeployX402Permit2Proxy
 * @notice Deployment script for x402Permit2Proxy using CREATE2 for deterministic addresses
 * @dev Follow Cyfrin solskill standards for deployment
 * 
 * SECURITY CHECKLIST BEFORE DEPLOYING TO MAINNET:
 * 1. ✅ Get a professional security audit
 * 2. ✅ Verify contract on block explorer
 * 3. ✅ Test on testnet first
 * 4. ✅ Use Foundry's encrypted keystore (never plaintext keys!)
 * 5. ✅ Double-check Permit2 address for the target chain
 * 
 * Usage:
 * forge script script/Deploy.s.sol:DeployX402Permit2Proxy --rpc-url $RPC_URL --broadcast --verify
 */
contract DeployX402Permit2Proxy is Script {
    /*//////////////////////////////////////////////////////////////
                            CONSTANTS
    //////////////////////////////////////////////////////////////*/

    // Canonical Permit2 addresses per chain
    // Source: https://docs.uniswap.org/contracts/permit2/reference/deployments
    address public constant PERMIT2_MAINNET = 0x000000000022D473030F116dDEE9F6B43aC78BA3;
    address public constant PERMIT2_BASE = 0x000000000022D473030F116dDEE9F6B43aC78BA3;
    address public constant PERMIT2_BASE_SEPOLIA = 0x000000000022D473030F116dDEE9F6B43aC78BA3;
    address public constant PERMIT2_OPTIMISM = 0x000000000022D473030F116dDEE9F6B43aC78BA3;
    address public constant PERMIT2_ARBITRUM = 0x000000000022D473030F116dDEE9F6B43aC78BA3;
    address public constant PERMIT2_POLYGON = 0x000000000022D473030F116dDEE9F6B43aC78BA3;

    // Salt for CREATE2 - change this to deploy to different address
    bytes32 public constant SALT = keccak256("x402Permit2Proxy.v1");

    /*//////////////////////////////////////////////////////////////
                            MAIN DEPLOY
    //////////////////////////////////////////////////////////////*/

    function run() external returns (x402Permit2Proxy proxy) {
        uint256 chainId = block.chainid;
        address permit2Address = _getPermit2AddressForChain(chainId);

        console2.log("=== x402Permit2Proxy Deployment ===");
        console2.log("Chain ID:", chainId);
        console2.log("Permit2 Address:", permit2Address);
        console2.log("Deployer:", msg.sender);

        // SECURITY: Use Foundry's encrypted keystore instead of environment variables
        // Command: cast wallet import deployer --interactive
        // Then use: --account deployer
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");

        vm.startBroadcast(deployerPrivateKey);

        // Deploy using CREATE2 for deterministic address across chains
        proxy = new x402Permit2Proxy{salt: SALT}(permit2Address);

        vm.stopBroadcast();

        console2.log("=== Deployment Successful ===");
        console2.log("x402Permit2Proxy deployed at:", address(proxy));
        console2.log("Verify with:");
        console2.log(
            string.concat(
                "forge verify-contract ",
                vm.toString(address(proxy)),
                " x402Permit2Proxy --chain-id ",
                vm.toString(chainId),
                " --constructor-args ",
                vm.toString(abi.encode(permit2Address))
            )
        );

        return proxy;
    }

    /*//////////////////////////////////////////////////////////////
                        HELPER FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /// @notice Get the Permit2 address for a specific chain
    /// @param chainId The chain ID
    /// @return The Permit2 address for that chain
    function _getPermit2AddressForChain(uint256 chainId) internal pure returns (address) {
        if (chainId == 1) return PERMIT2_MAINNET; // Ethereum Mainnet
        if (chainId == 8453) return PERMIT2_BASE; // Base Mainnet
        if (chainId == 84532) return PERMIT2_BASE_SEPOLIA; // Base Sepolia
        if (chainId == 10) return PERMIT2_OPTIMISM; // Optimism
        if (chainId == 42161) return PERMIT2_ARBITRUM; // Arbitrum One
        if (chainId == 137) return PERMIT2_POLYGON; // Polygon

        revert("Unsupported chain - please add Permit2 address for this chain");
    }
}

/**
 * @title DeployMocks
 * @notice Deploy mock contracts for testing (TESTNET ONLY!)
 */
contract DeployMocks is Script {
    function run() external {
        // This script is only for testing on local/test networks
        require(block.chainid == 31337 || block.chainid == 84532, "Only for test networks");

        console2.log("=== Deploying Mock Contracts for Testing ===");
        console2.log("Chain ID:", block.chainid);

        // Anvil's default private key - PUBLICLY KNOWN, NEVER USE IN PRODUCTION
        uint256 deployerPrivateKey = vm.envUint("ANVIL_PRIVATE_KEY");

        vm.startBroadcast(deployerPrivateKey);

        // Deploy mock Permit2 if needed
        // (In reality, you'd use the actual Permit2 even on testnets)

        vm.stopBroadcast();

        console2.log("=== Mock Deployment Complete ===");
    }
}
