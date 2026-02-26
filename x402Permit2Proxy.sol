// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/**
 * @title x402Permit2Proxy
 * @author Boris
 * @custom:security-contact security@example.com
 * @notice Production-grade implementation of X402 Permit2 Proxy for gasless ERC-20 payments
 * @dev This contract acts as the authorized spender for Permit2, enforcing destination integrity via witness pattern
 * 
 * IMPORTANT: Get a professional audit before deploying to mainnet!
 * 
 * This contract will be deployed via CREATE2 to the same address across all EVM chains.
 */

import {ISignatureTransfer} from "permit2/src/interfaces/ISignatureTransfer.sol";

/*//////////////////////////////////////////////////////////////
                            INTERFACES
//////////////////////////////////////////////////////////////*/

/// @notice Interface for EIP-2612 Permit Support
interface IERC20Permit {
    function permit(
        address owner,
        address spender,
        uint256 value,
        uint256 deadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external;
}

/*//////////////////////////////////////////////////////////////
                            MAIN CONTRACT
//////////////////////////////////////////////////////////////*/

contract x402Permit2Proxy {
    /*//////////////////////////////////////////////////////////////
                            STATE VARIABLES
    //////////////////////////////////////////////////////////////*/

    ISignatureTransfer public immutable PERMIT2;

    /*//////////////////////////////////////////////////////////////
                                EVENTS
    //////////////////////////////////////////////////////////////*/

    event x402PermitTransfer(
        address indexed from,
        address indexed to,
        uint256 amount,
        address indexed asset
    );

    /*//////////////////////////////////////////////////////////////
                                ERRORS
    //////////////////////////////////////////////////////////////*/

    error x402Permit2Proxy__PaymentTooEarly(uint256 currentTime, uint256 validAfter);
    error x402Permit2Proxy__AmountExceedsPermitted(uint256 requested, uint256 permitted);

    /*//////////////////////////////////////////////////////////////
                            TYPE DECLARATIONS
    //////////////////////////////////////////////////////////////*/

    /// @notice EIP-712 Type Definition for Witness
    string public constant WITNESS_TYPE_STRING =
        "Witness witness)Witness(bytes extra,address to,uint256 validAfter)TokenPermissions(address token,uint256 amount)";

    bytes32 public constant WITNESS_TYPEHASH =
        keccak256("Witness(bytes extra,address to,uint256 validAfter)");

    /// @notice Witness struct enforces payment destination integrity
    /// @dev The 'to' address cannot be modified by the facilitator
    /// @dev Field order MUST match WITNESS_TYPE_STRING for correct EIP-712 encoding
    struct Witness {
        bytes extra;
        address to;
        uint256 validAfter;
    }

    /// @notice Struct to group EIP-2612 parameters and reduce stack depth
    struct EIP2612Permit {
        uint256 value;
        uint256 deadline;
        bytes32 r;
        bytes32 s;
        uint8 v;
    }

    /*//////////////////////////////////////////////////////////////
                            CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    /// @notice Initialize the proxy with the canonical Permit2 contract address
    /// @param permit2Address The address of the Permit2 contract
    constructor(address permit2Address) {
        PERMIT2 = ISignatureTransfer(permit2Address);
    }

    /*//////////////////////////////////////////////////////////////
                    EXTERNAL STATE-CHANGING FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /// @notice Settles a payment using standard Permit2 signature
    /// @param permit The permit transfer from parameters
    /// @param amount The amount to transfer
    /// @param owner The owner of the tokens
    /// @param witness The witness data enforcing destination
    /// @param signature The signature authorizing the transfer
    function settle(
        ISignatureTransfer.PermitTransferFrom calldata permit,
        uint256 amount,
        address owner,
        Witness calldata witness,
        bytes calldata signature
    ) external {
        _settleInternal(permit, amount, owner, witness, signature);
    }

    /// @notice Extension: Settles a payment using EIP-2612 Permit for the allowance
    /// @dev This enables gasless approval by using EIP-2612 permit
    /// @param permit2612 The EIP-2612 permit parameters
    /// @param amount The amount to transfer
    /// @param permit The permit transfer from parameters
    /// @param owner The owner of the tokens
    /// @param witness The witness data enforcing destination
    /// @param signature The signature authorizing the transfer
    function settleWith2612(
        EIP2612Permit calldata permit2612,
        uint256 amount,
        ISignatureTransfer.PermitTransferFrom calldata permit,
        address owner,
        Witness calldata witness,
        bytes calldata signature
    ) external {
        // Submit the EIP-2612 Permit to the Token contract
        IERC20Permit(permit.permitted.token).permit(
            owner,
            address(PERMIT2),
            permit2612.value,
            permit2612.deadline,
            permit2612.v,
            permit2612.r,
            permit2612.s
        );

        // Execute Permit2 Settlement
        _settleInternal(permit, amount, owner, witness, signature);
    }

    /*//////////////////////////////////////////////////////////////
                    INTERNAL STATE-CHANGING FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /// @notice Internal settlement logic shared by both settlement methods
    /// @param permit The permit transfer from parameters
    /// @param amount The amount to transfer
    /// @param owner The owner of the tokens
    /// @param witness The witness data enforcing destination
    /// @param signature The signature authorizing the transfer
    function _settleInternal(
        ISignatureTransfer.PermitTransferFrom calldata permit,
        uint256 amount,
        address owner,
        Witness calldata witness,
        bytes calldata signature
    ) internal {
        // Revert early with custom error if payment is too early
        if (block.timestamp < witness.validAfter) {
            revert x402Permit2Proxy__PaymentTooEarly(block.timestamp, witness.validAfter);
        }

        // Revert early with custom error if amount exceeds permitted
        if (amount > permit.permitted.amount) {
            revert x402Permit2Proxy__AmountExceedsPermitted(amount, permit.permitted.amount);
        }

        ISignatureTransfer.SignatureTransferDetails memory transferDetails =
            ISignatureTransfer.SignatureTransferDetails({to: witness.to, requestedAmount: amount});

        // Reconstruct witness hash to enforce integrity
        // Field order: extra (hashed), to, validAfter - must match WITNESS_TYPEHASH
        bytes32 witnessHash = keccak256(
            abi.encode(WITNESS_TYPEHASH, keccak256(witness.extra), witness.to, witness.validAfter)
        );

        // Execute the permit witness transfer
        PERMIT2.permitWitnessTransferFrom(
            permit, transferDetails, owner, witnessHash, WITNESS_TYPE_STRING, signature
        );

        emit x402PermitTransfer(owner, transferDetails.to, transferDetails.requestedAmount, permit.permitted.token);
    }
}
