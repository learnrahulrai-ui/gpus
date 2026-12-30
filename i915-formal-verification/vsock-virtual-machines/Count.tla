------------------------------- MODULE Count -------------------------------
(* What the sender may send, and what the receiver accepts. Linux virtio-vsock, SOCK_SEQPACKET.
   Unit of room: 64 bytes, so that the numbers stay small: Buf = 40 is a buffer of 2560 bytes,
   Head = 9 is SKB_TRUESIZE(0) = 576 bytes. The real default is 262144 bytes, same rule.

   Sender   (virtio_transport_get_credit):  tx_cnt - peer_fwd_cnt + len <= buf_alloc             only bytes
   Receiver (virtio_transport_inc_rx_pkt):  buf_used + len <= buf_alloc  AND
                                            (queue length + 1) * SKB_TRUESIZE(0) <= buf_alloc     bytes and packets
   If the receiver says no, it closes the connection.                                              *)
EXTENDS Naturals

CONSTANTS Buf, Head, MaxLen, CountsPackets

VARIABLES bytes,     \* bytes in the queue = bytes the sender knows to be unread (updates arrive at once here)
          packets,   \* packets in the queue, each is one message
          alive      \* FALSE: connection was closed by the receiver
vars == <<bytes, packets, alive>>

Init == bytes = 0 /\ packets = 0 /\ alive = TRUE

SenderMay(len)      == bytes + len <= Buf
ReceiverTakes(len)  == /\ bytes + len <= Buf
                       /\ CountsPackets => (packets + 1) * Head <= Buf

Send(len) ==
  /\ alive /\ SenderMay(len)
  /\ IF ReceiverTakes(len) THEN bytes' = bytes + len /\ packets' = packets + 1 /\ UNCHANGED alive
                           ELSE alive' = FALSE /\ UNCHANGED <<bytes, packets>>

ReadAll == alive /\ packets > 0 /\ bytes' = 0 /\ packets' = 0 /\ UNCHANGED alive

Next == (\E len \in 1..MaxLen : Send(len)) \/ ReadAll \/ (~alive /\ UNCHANGED vars)
Spec == Init /\ [][Next]_vars

(* A sender which keeps to the room it was promised never loses its connection. *)
PromiseHolds == alive
=============================================================================
