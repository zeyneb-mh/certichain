// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title CertiChain — registre de diplômes infalsifiables
/// @notice Seule la racine de Merkle de chaque diplôme est stockée : aucune donnée personnelle on-chain.
contract CertiChain {
    struct Issuer {
        string name;
        bool active;
    }

    struct Record {
        address issuer;
        uint64 issuedAt;
        bool revoked;
        string revokeReason;
    }

    address public authority;
    mapping(address => Issuer) public issuers;
    mapping(bytes32 => Record) private records;

    event IssuerAdded(address indexed issuer, string name);
    event IssuerRemoved(address indexed issuer);
    event DiplomaIssued(bytes32 indexed root, address indexed issuer);
    event DiplomaRevoked(bytes32 indexed root, address indexed issuer, string reason);
    event AuthorityTransferred(address indexed previous, address indexed next);

    error NotAuthority();
    error NotActiveIssuer();
    error AlreadyIssued(bytes32 root);
    error UnknownDiploma(bytes32 root);
    error NotOriginalIssuer();
    error AlreadyRevoked(bytes32 root);

    modifier onlyAuthority() {
        if (msg.sender != authority) revert NotAuthority();
        _;
    }

    modifier onlyActiveIssuer() {
        if (!issuers[msg.sender].active) revert NotActiveIssuer();
        _;
    }

    constructor() {
        authority = msg.sender;
    }

    // ---------- Autorité (ministère) ----------

    function addIssuer(address issuer, string calldata name) external onlyAuthority {
        issuers[issuer] = Issuer(name, true);
        emit IssuerAdded(issuer, name);
    }

    function removeIssuer(address issuer) external onlyAuthority {
        issuers[issuer].active = false;
        emit IssuerRemoved(issuer);
    }

    function transferAuthority(address next) external onlyAuthority {
        emit AuthorityTransferred(authority, next);
        authority = next;
    }

    // ---------- Universités ----------

    function issue(bytes32 root) public onlyActiveIssuer {
        if (records[root].issuer != address(0)) revert AlreadyIssued(root);
        records[root] = Record(msg.sender, uint64(block.timestamp), false, "");
        emit DiplomaIssued(root, msg.sender);
    }

    /// @notice Émission d'une promotion entière en une seule transaction.
    function issueBatch(bytes32[] calldata roots) external onlyActiveIssuer {
        for (uint256 i = 0; i < roots.length; i++) {
            issue(roots[i]);
        }
    }

    function revoke(bytes32 root, string calldata reason) external {
        Record storage r = records[root];
        if (r.issuer == address(0)) revert UnknownDiploma(root);
        if (r.issuer != msg.sender) revert NotOriginalIssuer();
        if (r.revoked) revert AlreadyRevoked(root);
        r.revoked = true;
        r.revokeReason = reason;
        emit DiplomaRevoked(root, msg.sender, reason);
    }

    // ---------- Vérification (lecture gratuite, ouverte à tous) ----------

    function verify(bytes32 root)
        external
        view
        returns (
            bool exists,
            address issuer,
            string memory issuerName,
            uint64 issuedAt,
            bool revoked,
            string memory revokeReason,
            bool issuerActive
        )
    {
        Record storage r = records[root];
        exists = r.issuer != address(0);
        issuer = r.issuer;
        issuerName = issuers[r.issuer].name;
        issuedAt = r.issuedAt;
        revoked = r.revoked;
        revokeReason = r.revokeReason;
        issuerActive = issuers[r.issuer].active;
    }
}
